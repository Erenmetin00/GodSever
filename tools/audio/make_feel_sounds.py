"""Writes all provisional (G0) combat sounds to assets/audio/. Same script, same bytes.

Run from the project folder:  python tools/audio/make_feel_sounds.py
Then check:                   python tools/audio/check_sounds.py
"""
import concurrent.futures
import pathlib
import sys

import synth as s

OUT = pathlib.Path(__file__).resolve().parents[2] / "assets" / "audio"
# Bars and plates that are free at both ends: never in tune, so it reads as metal and not as a note.
STEEL = (1.0, 2.76, 5.40, 8.93, 13.34)
PLATE = (1.0, 1.59, 2.14, 2.92, 3.60, 4.61)


def impact(r, body_hz, body_s, crunch_hz, crunch_s, ring_hz, ring_s, ring_gain, density, length, knock=0.0):
    """Transient, low body, crunch, short metal and a tail. Weight = lower body, longer tail, less ring."""
    out = s.silence(length)
    shift = r.uniform(0.94, 1.06)
    s.add(out, s.noise(r, 0.012, s.line(7000, 4000), s.hit_envelope(0.012, 0.0005, 0.003)), 1.1)
    s.add(out, s.thump(length, body_hz * 3.2 * shift, body_hz * shift, 0.018, body_s), 1.0)
    if knock > 0.0:
        # Hard wood-like middle. Small speakers play this and not the body, so weight must not rest on bass alone.
        s.add(out, s.thump(0.3, 640 * shift, 235 * shift, 0.012, 0.050), knock)
        s.add(out, s.thump(0.3, 900 * shift, 410 * shift, 0.010, 0.032), knock * 0.6)
    grit = s.noise(r, crunch_s * 5, s.line(crunch_hz * shift, crunch_hz * 0.35), s.hit_envelope(crunch_s * 5, 0.001, crunch_s), 0.4)
    # Broken into grains, otherwise it is a hiss.
    grain = 1.0
    for i in range(len(grit)):
        if i % 160 == 0:
            grain = r.uniform(0.25, 1.0)
        grit[i] *= grain
    s.add(out, grit, 1.5)
    out = s.drive(out, density)
    s.add(out, s.modes(r, min(ring_s * 5, length), ring_hz * shift, STEEL, ring_s), ring_gain, 0.001)
    s.add(out, s.noise(r, length, s.line(500, 120), s.hit_envelope(length, 0.02, length * 0.28)), 0.35)
    return out


def whoosh(r, length, peak, low_hz, high_hz, body=0.0):
    """Air around the blade; loudest at `peak`, where the hit frames begin."""
    shift = r.uniform(0.93, 1.07)
    sweep = s.curve([(0.0, low_hz * shift), (peak, high_hz * shift), (1.0, low_hz * 0.7 * shift)])
    out = s.noise(r, length, sweep, s.swell(peak, 1.6), 0.75)
    if body > 0.0:
        s.add(out, s.noise(r, length, s.curve([(0.0, 90), (peak, 260 * shift), (1.0, 80)]), s.swell(peak, 1.2)), body)
    return out


def hit_light(r):
    return s.finish(impact(r, 94, 0.055, 3200, 0.020, 620, 0.045, 0.16, 1.5, 0.28), -3)


def hit_heavy(r):
    return s.finish(impact(r, 58, 0.120, 1700, 0.055, 330, 0.090, 0.17, 2.4, 0.62, 0.9), -2)


def hit_aerial(r):
    return s.finish(impact(r, 105, 0.050, 3600, 0.018, 760, 0.050, 0.17, 1.4, 0.27), -3)


def hit_launcher(r):
    out = impact(r, 64, 0.100, 2000, 0.045, 380, 0.100, 0.17, 2.1, 0.60, 0.9)
    # Air that rushes upwards after the blow.
    s.add(out, s.noise(r, 0.42, s.line(500, 2600), s.swell(0.35), 0.8), 0.45, 0.03)
    return s.finish(out, -2.4)


def hit_finisher(r):
    out = impact(r, 52, 0.160, 1500, 0.075, 270, 0.120, 0.17, 2.8, 0.95, 1.0)
    # Ground answers a moment later.
    s.add(out, s.thump(0.5, 95, 44, 0.05, 0.12), 0.5, 0.055)
    s.add(out, s.noise(r, 0.6, s.line(900, 200), s.hit_envelope(0.6, 0.01, 0.12)), 0.6, 0.06)
    return s.finish(out, -2)


def player_hit(r):
    out = impact(r, 66, 0.090, 900, 0.040, 240, 0.030, 0.04, 1.8, 0.40, 0.7)
    s.add(out, s.noise(r, 0.25, s.line(700, 250), s.hit_envelope(0.25, 0.004, 0.05)), 0.7)
    return s.finish(out, -2)


def guard(r):
    out = s.silence(0.34)
    shift = r.uniform(0.95, 1.05)
    s.add(out, s.thump(0.25, 260, 95, 0.012, 0.05), 0.9)
    s.add(out, s.modes(r, 0.30, 410 * shift, PLATE, 0.055), 0.28)
    s.add(out, s.noise(r, 0.06, s.line(3000, 900), s.hit_envelope(0.06, 0.0008, 0.014)), 0.9)
    return s.finish(s.drive(out, 1.3), -4)


def guard_break(r):
    out = impact(r, 60, 0.120, 2200, 0.050, 300, 0.110, 0.20, 2.0, 0.75, 0.8)
    for n in range(7):
        shard = s.modes(r, 0.14, r.uniform(700, 1900), PLATE, 0.030)
        s.add(out, shard, 0.10, 0.04 + 0.035 * n + r.uniform(0.0, 0.02))
    return s.finish(out, -1.5)


def parry(r):
    """Sharp, bright and clean: the opposite of every other impact. It has to cut through anything."""
    out = s.silence(0.85)
    shift = r.uniform(0.985, 1.015)
    s.add(out, s.noise(r, 0.008, s.line(7500, 6000), s.hit_envelope(0.008, 0.0004, 0.002)), 1.4)
    s.add(out, s.modes(r, 0.80, 1480 * shift, (1.0, 1.51, 2.76, 4.07, 5.40), 0.17, 0.004), 0.42)
    # Two close partials beat against each other, which makes the ring shimmer.
    s.add(out, s.modes(r, 0.80, 1493 * shift, (1.0, 2.76), 0.20, 0.002), 0.25)
    s.add(out, s.thump(0.16, 420, 130, 0.010, 0.030), 0.55)
    return s.finish(out, -2.6)


def perfect_dodge(r):
    """Time draws in and lets go: air backwards, then a soft low note."""
    out = s.noise(r, 0.30, s.line(400, 5200), s.curve([(0.0, 0.0), (0.88, 1.0), (1.0, 0.0)]), 0.9)
    s.add(out, s.modes(r, 0.50, 740 * r.uniform(0.99, 1.01), (1.0, 2.0, 3.01), 0.13, 0.002), 0.22, 0.27)
    s.add(out, s.thump(0.40, 120, 62, 0.04, 0.11), 0.55, 0.26)
    return s.finish(out, -5)


def swing_light(r):
    return s.finish(whoosh(r, 0.26, 0.50, 320, 1400, 0.4), -9)


def swing_heavy(r):
    return s.finish(whoosh(r, 0.46, 0.55, 130, 620, 1.3), -6)


def swing_aerial(r):
    return s.finish(whoosh(r, 0.23, 0.48, 420, 1900, 0.2), -9.5)


def dash(r):
    out = whoosh(r, 0.24, 0.22, 380, 1700, 0.3)
    s.add(out, s.noise(r, 0.07, s.line(1100, 400), s.hit_envelope(0.07, 0.002, 0.018)), 0.6)
    return s.finish(out, -10)


def jump(r):
    out = whoosh(r, 0.18, 0.30, 350, 1300, 0.2)
    s.add(out, s.thump(0.09, 170, 90, 0.015, 0.022), 0.35)
    return s.finish(out, -12)


def land(r):
    out = s.thump(0.20, 150, 58, 0.018, 0.045)
    s.add(out, s.noise(r, 0.16, s.line(1400, 300), s.hit_envelope(0.16, 0.002, 0.030)), 0.8)
    return s.finish(out, -9)


def guard_up(r):
    out = s.noise(r, 0.10, s.line(900, 2600), s.swell(0.4), 0.8)
    s.add(out, s.modes(r, 0.16, 880 * r.uniform(0.97, 1.03), PLATE, 0.025), 0.16, 0.045)
    return s.finish(out, -12)


def tele_normal(r):
    """Quiet scrape of a weapon being raised."""
    out = s.noise(r, 0.30, s.line(1200, 3000), s.swell(0.6), 1.0)
    s.add(out, s.modes(r, 0.25, 1250, PLATE, 0.05), 0.06, 0.12)
    return s.finish(out, -11)


def tele_crushing(r):
    """Low horn that bends downwards, twice: weight is coming."""
    out = s.silence(0.55)
    for at, gain in ((0.0, 0.8), (0.17, 1.0)):
        note = s.tone(0.34, s.line(150, 104), s.curve([(0.0, 0.0), (0.06, 1.0), (0.5, 0.7), (1.0, 0.0)]),
                      ((1.0, 1.0), (2.0, 0.6), (3.0, 0.42), (4.0, 0.2), (5.0, 0.14)))
        s.add(out, note, gain, at)
    return s.finish(s.drive(out, 0.9), -3)


def tele_unparryable(r):
    """Dissonant scream that climbs until the strike: get out."""
    out = s.tone(0.55, s.line(520, 1180), s.curve([(0.0, 0.0), (0.05, 0.6), (0.85, 1.0), (1.0, 0.0)]),
                 ((1.0, 1.0), (1.414, 0.8), (2.12, 0.4), (3.37, 0.18)))
    # Fast pulses, so it differs from the other cues in rhythm as well.
    for i in range(len(out)):
        out[i] *= 0.62 + 0.38 * s.math.sin(s.TAU * 21.0 * i / s.RATE)
    s.add(out, s.noise(r, 0.55, s.line(1500, 5000), s.line(0.0, 0.5), 0.9), 0.5)
    return s.finish(out, -3)


def tele_clash(r):
    """One clear bell: meet it."""
    out = s.modes(r, 0.80, 587, (1.0, 2.0, 2.99, 4.2, 5.43), 0.24, 0.001)
    s.add(out, s.noise(r, 0.010, s.line(6000, 4000), s.hit_envelope(0.010, 0.0005, 0.002)), 0.8)
    return s.finish(out, -3)


def levy_death(r):
    """Empty armour falls apart; the breath inside leaves."""
    out = s.noise(r, 0.85, s.line(1300, 200), s.swell(0.22, 0.8), 0.7)
    for n in range(9):
        plate = s.modes(r, 0.22, r.uniform(260, 900), PLATE, 0.045)
        s.add(out, plate, 0.20 * (1.0 - 0.07 * n), 0.05 + 0.062 * n + r.uniform(0.0, 0.03))
    for at in (0.10, 0.36):
        s.add(out, s.thump(0.25, 130, 55, 0.02, 0.06), 0.7, at)
    return s.finish(out, -4)


def charge_low(r):
    """A latch that falls into place. Dry and short: it is a mark in time, not an event."""
    out = s.silence(0.22)
    s.add(out, s.noise(r, 0.010, s.line(5000, 3000), s.hit_envelope(0.010, 0.0004, 0.002)), 0.9)
    s.add(out, s.modes(r, 0.20, 520, STEEL, 0.040, 0.004), 0.35)
    s.add(out, s.thump(0.12, 210, 120, 0.010, 0.030), 0.6)
    return s.finish(out, -8)


def charge_full(r):
    """The same latch a fifth higher, twice, with a low note that stays: nothing more to gain."""
    out = s.silence(0.50)
    for at, gain in ((0.0, 0.7), (0.055, 1.0)):
        s.add(out, s.noise(r, 0.010, s.line(6000, 3500), s.hit_envelope(0.010, 0.0004, 0.002)), 0.9 * gain, at)
        s.add(out, s.modes(r, 0.35, 780, STEEL, 0.070, 0.004), 0.35 * gain, at)
    s.add(out, s.thump(0.45, 160, 88, 0.020, 0.110), 0.32, 0.055)
    return s.finish(out, -6)


def sever_draw(r):
    """Everything holds its breath: air is drawn in, the blade scrapes along something."""
    out = s.noise(r, 0.70, s.line(260, 3400), s.curve([(0.0, 0.0), (0.12, 0.35), (0.90, 1.0), (1.0, 0.0)]), 0.9)
    s.add(out, s.modes(r, 0.60, 980, PLATE, 0.14, 0.02), 0.10, 0.03)
    s.add(out, s.tone(0.70, s.line(74, 58), s.curve([(0.0, 0.0), (0.2, 0.8), (1.0, 0.0)]), ((1.0, 1.0), (2.0, 0.5), (3.0, 0.3))), 0.5)
    return s.finish(out, -7)


def sever_hit(r):
    """The heaviest sound of the kit, then a wire that tears: the bond is cut."""
    out = impact(r, 46, 0.150, 1400, 0.090, 240, 0.130, 0.17, 3.0, 1.10, 1.5)
    s.add(out, s.noise(r, 0.09, s.line(3600, 800), s.hit_envelope(0.09, 0.0006, 0.022), 0.4), 0.7, 0.012)
    s.add(out, s.tone(0.55, s.line(420, 96), s.curve([(0.0, 0.0), (0.03, 1.0), (0.4, 0.3), (1.0, 0.0)]),
                      ((1.0, 1.0), (2.76, 0.4), (5.4, 0.1))), 0.3, 0.05)
    s.add(out, s.thump(0.6, 80, 38, 0.06, 0.16), 0.3, 0.07)
    return s.finish(out, -1.5)


def plunge_land(r):
    """Stone answers a heavy blade: low body, then falling grit."""
    out = impact(r, 48, 0.150, 1100, 0.085, 210, 0.060, 0.08, 2.6, 0.90, 0.9)
    for n in range(8):
        grit = s.noise(r, 0.05, s.line(2600, 900), s.hit_envelope(0.05, 0.001, 0.010), 0.8)
        s.add(out, grit, r.uniform(0.10, 0.26), 0.10 + 0.055 * n + r.uniform(0.0, 0.03))
    return s.finish(out, -2)


def absorb(r):
    """A blow that sinks in and stays there: no crunch, a slow dark swell."""
    out = s.thump(0.55, 190, 60, 0.030, 0.13)
    s.add(out, s.modes(r, 0.45, 230 * r.uniform(0.98, 1.02), PLATE, 0.10), 0.22)
    s.add(out, s.noise(r, 0.40, s.line(1300, 160), s.hit_envelope(0.40, 0.012, 0.08)), 0.8)
    return s.finish(s.drive(out, 1.2), -4)


def shield(r):
    """A tower shield takes the blow: broad plate, much duller and longer than Kael's own guard."""
    out = s.silence(0.46)
    shift = r.uniform(0.95, 1.05)
    s.add(out, s.thump(0.30, 190, 78, 0.014, 0.07), 1.0)
    s.add(out, s.modes(r, 0.42, 265 * shift, PLATE, 0.090), 0.34)
    s.add(out, s.noise(r, 0.05, s.line(2200, 700), s.hit_envelope(0.05, 0.0008, 0.012)), 0.9)
    return s.finish(s.drive(out, 1.5), -4)


def shield_break(r):
    """The plate splits and rings out while its halves fall: an opening."""
    out = impact(r, 62, 0.110, 2600, 0.050, 360, 0.120, 0.24, 2.0, 0.95, 0.9)
    s.add(out, s.modes(r, 0.70, 540 * r.uniform(0.98, 1.02), PLATE, 0.16), 0.22, 0.02)
    for n in range(2):
        s.add(out, s.modes(r, 0.30, r.uniform(280, 380), PLATE, 0.060), 0.24, 0.30 + 0.16 * n)
        s.add(out, s.thump(0.16, 150, 70, 0.015, 0.040), 0.45, 0.30 + 0.16 * n)
    return s.finish(out, -2)


def rank_up(r):
    """A chain link that is cut: a short tick and two quiet, open tones. Must not cover the fight."""
    out = s.silence(0.60)
    s.add(out, s.noise(r, 0.012, s.line(6500, 3500), s.hit_envelope(0.012, 0.0004, 0.003)), 0.8)
    s.add(out, s.modes(r, 0.50, 392, (1.0, 2.0, 3.01), 0.12, 0.002), 0.30)
    s.add(out, s.modes(r, 0.50, 588, (1.0, 2.0, 3.01), 0.14, 0.002), 0.30, 0.075)
    return s.finish(out, -10)


SOUNDS = (
    ("hit_light", hit_light, 5), ("hit_heavy", hit_heavy, 4), ("hit_aerial", hit_aerial, 4),
    ("hit_launcher", hit_launcher, 3), ("hit_finisher", hit_finisher, 3), ("hit_player", player_hit, 4),
    ("def_guard", guard, 4), ("def_guard_break", guard_break, 2), ("def_parry", parry, 3),
    ("def_perfect_dodge", perfect_dodge, 2), ("def_guard_up", guard_up, 2),
    ("gs_swing_light", swing_light, 4), ("gs_swing_heavy", swing_heavy, 4), ("gs_swing_aerial", swing_aerial, 4),
    ("kael_dash", dash, 3), ("kael_jump", jump, 2), ("kael_land", land, 3),
    ("tele_normal", tele_normal, 1), ("tele_crushing", tele_crushing, 1),
    ("tele_unparryable", tele_unparryable, 1), ("tele_clash", tele_clash, 1),
    ("levy_death", levy_death, 2),
    ("kael_charge_low", charge_low, 2), ("kael_charge_full", charge_full, 2), ("kael_plunge_land", plunge_land, 3),
    ("sever_draw", sever_draw, 1), ("sever_hit", sever_hit, 2), ("def_absorb", absorb, 2),
    ("shield_hit", shield, 4), ("shield_break", shield_break, 2), ("ui_rank_up", rank_up, 2),
)


def make(job):
    index, number = job
    name, recipe, _count = SOUNDS[index]
    file_name = f"sfx_{name}_{number:02d}"
    samples = recipe(s.source(file_name))
    s.write(OUT / f"{file_name}.wav", samples)
    return len(samples)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    jobs = [(i, n + 1) for i, (_name, _recipe, count) in enumerate(SOUNDS) for n in range(count)]
    with concurrent.futures.ProcessPoolExecutor(max_workers=3) as pool:
        samples = sum(pool.map(make, jobs))
    print(f"{len(jobs)} files, {samples / s.RATE:.1f} s of sound in {OUT}")


if __name__ == "__main__":
    sys.exit(main())
