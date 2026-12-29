"""Small synthesiser for provisional sounds. Standard library only, mono, floats around -1..1.

Everything is original: sounds are built from sines, noise and filters, no recording is used.
"""
import math
import random
import wave

RATE = 48000
TAU = math.tau


def silence(seconds):
    return [0.0] * int(seconds * RATE)


def add(target, layer, gain=1.0, at=0.0):
    """Mixes `layer` into `target`, `at` seconds after its start. Makes the target longer if needed."""
    start = int(at * RATE)
    missing = start + len(layer) - len(target)
    if missing > 0:
        target.extend([0.0] * missing)
    for i, value in enumerate(layer, start):
        target[i] += value * gain
    return target


def thump(seconds, high_hz, low_hz, drop_s, decay_s):
    """Body of an impact: a sine that falls in pitch, like a struck heavy membrane."""
    out = []
    phase = 0.0
    for i in range(int(seconds * RATE)):
        t = i / RATE
        phase += TAU * (low_hz + (high_hz - low_hz) * math.exp(-t / drop_s)) / RATE
        out.append(math.sin(phase) * math.exp(-t / decay_s))
    return out


def modes(rng, seconds, base_hz, ratios, decay_s, detune=0.01):
    """Struck metal or stone: inharmonic partials, high ones die first."""
    out = silence(seconds)
    for n, ratio in enumerate(ratios):
        hz = base_hz * ratio * (1.0 + rng.uniform(-detune, detune))
        if hz > RATE * 0.45:
            continue
        gain = 1.0 / (1.0 + 0.55 * n)
        # Rotating one complex number is much cheaper than a sine per sample.
        z = complex(0.0, -gain)
        decay = decay_s / (1.0 + 0.35 * n)
        step = math.exp(-1.0 / (decay * RATE)) * complex(math.cos(TAU * hz / RATE), math.sin(TAU * hz / RATE))
        for i in range(len(out)):
            out[i] += z.real
            z *= step
    return out


def noise(rng, seconds, cutoff, envelope, band=0.0):
    """Filtered noise. `cutoff` and `envelope` are functions of the position 0..1.

    band 0 = low pass, 1 = band pass. A state variable filter, updated every 32 samples.
    """
    count = int(seconds * RATE)
    out = [0.0] * count
    low = mid = 0.0
    f = gain = 0.0
    uniform = rng.random
    for i in range(count):
        if i % 32 == 0:
            place = i / count
            f = 2.0 * math.sin(math.pi * min(cutoff(place), 7500.0) / RATE)
            next_gain = envelope(min((i + 32) / count, 1.0))
            gain = envelope(place)
            slope = (next_gain - gain) / 32.0
        high = uniform() * 2.0 - 1.0 - low - 0.9 * mid
        mid += f * high
        low += f * mid
        out[i] = (low + (mid - low) * band) * gain
        gain += slope
    return out


def hit_envelope(seconds, attack_s, decay_s):
    """Fast rise, exponential fall, zero at the end."""
    def shape(place):
        t = place * seconds
        rise = min(t / attack_s, 1.0)
        return rise * math.exp(-max(t - attack_s, 0.0) / decay_s) * min((1.0 - place) * 12.0, 1.0)
    return shape


def swell(peak, sharpness=2.0):
    """Bell that is highest at `peak` (0..1) and zero at both ends."""
    def shape(place):
        side = place / peak if place < peak else (1.0 - place) / (1.0 - peak)
        return max(math.sin(side * math.pi * 0.5), 0.0) ** (2.0 * sharpness)
    return shape


def line(start, end):
    return lambda place: start + (end - start) * place


def curve(points):
    """Straight lines between (place, value)."""
    def shape(place):
        for (x0, y0), (x1, y1) in zip(points, points[1:]):
            if place <= x1:
                return y0 + (y1 - y0) * (place - x0) / (x1 - x0)
        return points[-1][1]
    return shape


def tone(seconds, hz, envelope, partials=((1.0, 1.0),)):
    """Sustained tone; `hz` and `envelope` are functions of the position 0..1."""
    count = int(seconds * RATE)
    out = [0.0] * count
    phase = 0.0
    for i in range(count):
        place = i / count
        phase += TAU * hz(place) / RATE
        out[i] = sum(math.sin(phase * ratio) * gain for ratio, gain in partials) * envelope(place)
    return out


def drive(samples, amount):
    """Soft clipping: makes an impact denser without higher peaks."""
    return [math.tanh(value * amount) for value in samples]


def finish(samples, peak_db, fade_s=0.02):
    """Removes DC, fades both ends and sets the peak."""
    out = []
    low = 0.0
    pole = math.exp(-TAU * 28.0 / RATE)
    for value in samples:
        low = value * (1.0 - pole) + low * pole
        out.append(value - low)
    fade_in = int(0.0008 * RATE)
    fade_out = min(int(fade_s * RATE), len(out) // 2)
    for i in range(fade_in):
        out[i] *= 0.5 - 0.5 * math.cos(math.pi * i / fade_in)
    for i in range(fade_out):
        out[-1 - i] *= i / fade_out
    # What the filter leaves of the mean, taken out under a window so that the ends stay at zero.
    count = len(out)
    mean = sum(out) / count
    for i in range(count):
        out[i] -= mean * (1.0 - math.cos(TAU * i / (count - 1)))
    highest = max(abs(value) for value in out)
    gain = 10.0 ** (peak_db / 20.0) / highest
    return [value * gain for value in out]


def write(path, samples):
    data = bytearray()
    for value in samples:
        data += int(round(value * 8388607.0)).to_bytes(3, "little", signed=True)
    with wave.open(str(path), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(3)
        file.setframerate(RATE)
        file.writeframes(bytes(data))


def source(name):
    """Own random numbers per file, so changing one sound leaves the others as they are."""
    return random.Random("godsever/" + name)
