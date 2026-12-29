"""Measures the sounds in assets/audio/. Exit code 1 if a limit is broken.

It proves the absence of clipping, DC and clicks at the ends. It cannot tell whether a sound is good.
Run:  python tools/audio/check_sounds.py
"""
import cmath
import math
import pathlib
import sys
import wave

FOLDER = pathlib.Path(__file__).resolve().parents[2] / "assets" / "audio"
MAX_PEAK_DB = -1.0
MAX_DC = 0.001
MAX_END = 0.003
MAX_SECONDS = 1.2
FFT_SIZE = 8192
# Small speakers play little below this; the last column shows how much energy is left for them.
SMALL_SPEAKER_HZ = 180.0
# Heavier must sound lower: (heavy, light), compared by mean centroid.
LOWER_THAN = (
    ("hit_heavy", "hit_light"), ("hit_finisher", "hit_heavy"), ("hit_light", "hit_aerial"),
    ("gs_swing_heavy", "gs_swing_light"), ("gs_swing_light", "gs_swing_aerial"),
    ("def_guard", "def_parry"), ("tele_crushing", "tele_clash"), ("tele_clash", "tele_unparryable"),
    ("shield_hit", "def_guard"), ("shield_hit", "shield_break"), ("sever_hit", "hit_heavy"),
    ("kael_plunge_land", "hit_heavy"), ("kael_charge_low", "kael_charge_full"),
)


def read(path):
    with wave.open(str(path), "rb") as file:
        form = (file.getnchannels(), file.getsampwidth(), file.getframerate())
        data = file.readframes(file.getnframes())
    return form, [int.from_bytes(data[i:i + 3], "little", signed=True) / 8388608.0 for i in range(0, len(data), 3)]


def true_peak(samples):
    """Peak between the samples: four times oversampling with a windowed sinc around the loud places."""
    highest = max(abs(value) for value in samples)
    result = highest
    for i in range(8, len(samples) - 8):
        if abs(samples[i]) < highest * 0.8:
            continue
        for part in (0.25, 0.5, 0.75):
            total = 0.0
            for k in range(-7, 9):
                x = math.pi * (part - k)
                total += samples[i + k] * math.sin(x) / x * (0.5 + 0.5 * math.cos(x / 9.0))
            result = max(result, abs(total))
    return result


def fft(values):
    if len(values) == 1:
        return values
    even, odd = fft(values[0::2]), fft(values[1::2])
    half = len(values) // 2
    turned = [cmath.exp(-2j * math.pi * k / len(values)) * odd[k] for k in range(half)]
    return [even[k] + turned[k] for k in range(half)] + [even[k] - turned[k] for k in range(half)]


def spectrum(samples):
    """Centre of the energy in Hz and share of it above 180 Hz, over the loudest part of the sound."""
    peak = max(range(len(samples)), key=lambda i: abs(samples[i]))
    start = max(min(peak - FFT_SIZE // 4, len(samples) - FFT_SIZE), 0)
    part = samples[start:start + FFT_SIZE]
    part += [0.0] * (FFT_SIZE - len(part))
    power = [abs(value) ** 2 for value in fft(part)[:FFT_SIZE // 2]]
    step = 48000 / FFT_SIZE
    heard = sum(p for k, p in enumerate(power) if k * step > SMALL_SPEAKER_HZ)
    return sum(k * p for k, p in enumerate(power)) / sum(power) * step, heard / sum(power)


def problems_of(form, samples, peak_db):
    found = []
    if form != (1, 3, 48000):
        found.append(f"format {form}")
    if peak_db > MAX_PEAK_DB:
        found.append("too loud")
    if abs(sum(samples) / len(samples)) > MAX_DC:
        found.append("DC")
    if max(abs(value) for value in samples[:1] + samples[-4:]) > MAX_END:
        found.append("click at an end")
    if len(samples) > MAX_SECONDS * 48000:
        found.append("too long")
    return found


def main():
    centres = {}
    bad = 0
    print(f"{'file':30} {'s':>5} {'dBTP':>6} {'RMS':>6} {'DC':>9} {'centre Hz':>9} {'>180Hz':>6}")
    for path in sorted(FOLDER.glob("sfx_*.wav")):
        form, samples = read(path)
        peak_db = 20.0 * math.log10(true_peak(samples))
        rms = 10.0 * math.log10(sum(value * value for value in samples) / len(samples))
        centre, heard = spectrum(samples)
        centres.setdefault(path.stem[4:-3], []).append(centre)
        found = problems_of(form, samples, peak_db)
        bad += len(found)
        print(f"{path.stem:30} {len(samples) / 48000:5.2f} {peak_db:6.2f} {rms:6.1f} "
              f"{sum(samples) / len(samples):9.6f} {centre:9.0f} {heard:6.0%} {' '.join(found)}")
    mean = {name: sum(values) / len(values) for name, values in centres.items()}
    for low, high in LOWER_THAN:
        fine = low in mean and high in mean and mean[low] < mean[high]
        bad += not fine
        print(f"{'ok ' if fine else 'BAD'} {low} {mean.get(low, 0):.0f} Hz < {high} {mean.get(high, 0):.0f} Hz")
    print(f"{sum(map(len, centres.values()))} files, {bad} problems")
    return 1 if bad or not centres else 0


if __name__ == "__main__":
    sys.exit(main())
