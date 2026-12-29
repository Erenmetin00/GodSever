"""Key tables to smooth channels. Same monotone cubic as PathCurve: never overshoots, two equal keys stand still."""


def _slope(frames, values, i, period):
    last = len(frames) - 1
    if period is None and i in (0, last):
        return 0.0
    # In a loop the first and the last key are the same moment.
    before_i, after_i = (last - 1, 1) if i in (0, last) else (i - 1, i + 1)
    width_before = frames[last] - frames[last - 1] if i in (0, last) else frames[i] - frames[i - 1]
    width_after = frames[1] - frames[0] if i in (0, last) else frames[i + 1] - frames[i]
    before = (values[i] - values[before_i]) / width_before
    after = (values[after_i] - values[i]) / width_after
    if before * after <= 0:
        return 0.0
    a, b = 2 * width_after + width_before, width_after + 2 * width_before
    return (a + b) / (a / before + b / after)


def sample(keys, frame, period=None):
    """keys: [(frame, value, ...), ...] rising. Returns a tuple of values."""
    if len(keys) == 1:
        return tuple(keys[0][1:])
    frames = [key[0] for key in keys]
    i = 0
    while i < len(keys) - 2 and frame >= frames[i + 1]:
        i += 1
    width = frames[i + 1] - frames[i]
    t = max(0.0, min(1.0, (frame - frames[i]) / width))
    result = []
    for channel in range(1, len(keys[0])):
        values = [key[channel] for key in keys]
        a, b = values[i], values[i + 1]
        ma = _slope(frames, values, i, period) * width
        mb = _slope(frames, values, i + 1, period) * width
        result.append(a * (2 * t**3 - 3 * t**2 + 1) + ma * (t**3 - 2 * t**2 + t)
                      + b * (3 * t**2 - 2 * t**3) + mb * (t**3 - t**2))
    return tuple(result)


def smooth(values, sigma):
    """Gaussian over a list of floats, ends held."""
    import math
    reach = int(math.ceil(sigma * 3))
    weights = [math.exp(-0.5 * (i / sigma) ** 2) for i in range(-reach, reach + 1)]
    total = sum(weights)
    last = len(values) - 1
    return [sum(w * values[max(0, min(last, i + k - reach))] for k, w in enumerate(weights)) / total
            for i in range(len(values))]


def step(a, b, x):
    if a == b:
        return 1.0 if x >= b else 0.0
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def clamp(x, low=0.0, high=1.0):
    return max(low, min(high, x))
