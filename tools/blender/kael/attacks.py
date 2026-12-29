"""Body of an attack, derived from its data: the weapon is given by HitPathData, the step by motion_keys, the rhythm
by startup and active frames. The hips lead, the chest follows, the hands stay on the handle.
"""
import math

from curves import clamp, smooth, step
from solver import Spec

HIPS_LEAD = 3.0
CHEST_LEAD = 1.0
FULL_STAGGER = 24.0
## A foot may stay behind this far before it is dragged along.
MAX_LAG = 0.42
LUNGE = 0.2


def _angle(x, forward):
    return math.degrees(math.atan2(x, forward))


def _turns(action):
    """Weapon angle to the right without jumps at 180 degrees, and whether the weapon goes all the way round."""
    result, last = [], None
    for frame in range(action.total + 1):
        x, y, z = action.direction_at(frame)
        flat = math.hypot(x, z)
        angle = _angle(x, -z) if flat > 0.35 else (last if last is not None else 0.0)
        if last is not None:
            while angle - last > 180:
                angle -= 360
            while angle - last < -180:
                angle += 360
        last = angle
        result.append(angle)
    active = result[action.startup:action.last_active + 1]
    return result, abs(active[-1] - active[0]) > 300


def _chest_yaw(action, frame):
    grip = action.grip_at(frame)
    blade = action.direction_at(frame)
    flat = math.hypot(blade[0], blade[2])
    yaw = -1.1 * _angle(grip[0], 0.45 - grip[2])
    yaw -= 0.13 * _angle(blade[0], -blade[2]) * clamp(flat * 1.6 - 0.6)
    return clamp(yaw, -68, 68)


def _chest_pitch(action, frame):
    x, y, z = action.grip_at(frame)
    reach = step(0.15, 0.85, -z)
    return 3 + 24 * reach + 16 * clamp((1.0 - y) / 0.3) - 14 * clamp((y - 1.4) / 0.4) * (1 - reach)


def _phases(action, frame):
    wind = step(0, action.startup * 0.65, frame)
    drive = step(action.startup - 4, action.startup + 2, frame)
    settle = 1 - step(action.last_active + action.recovery * 0.2, action.total - 1, frame)
    return wind * (1 - drive), drive * settle


def _ground_feet(action, frame, spin):
    """Planted feet stand still in the world, so in the clip they move back as the actor moves forward."""
    neutral = Spec()
    moved = action.motion_at(frame)
    whole = action.motion_at(action.total)
    land = action.startup + 1
    start = next((f for f in range(action.total) if action.motion_at(f) > 0.12 * whole), 0)
    start = max(0, min(start, land - 5))
    left, right = list(neutral.left_foot), list(neutral.right_foot)

    # Front foot: planted, one long step into the cut, planted, small step back into the stance.
    front = left[2]
    at_start = front - action.motion_at(start)
    if frame <= start:
        left[2] = front - moved
    elif frame <= land:
        t = step(start, land, frame)
        left[2] = at_start + (front + LUNGE - at_start) * t
        left[1] = 0.09 * math.sin(math.pi * t)
        left[4] = -14 * t * (1 - step(land - 2, land, frame))
    else:
        back = action.last_active + 9
        t = step(back, back + 8, frame)
        left[2] = (front + LUNGE - (moved - action.motion_at(land))) * (1 - t) + front * t
        left[1] = 0.04 * math.sin(math.pi * t)

    # Rear foot: pushes off, is dragged when the step is long, then closes up.
    rear = right[2]
    close = action.last_active + 2
    t = step(close, close + 7, frame)
    lag = min(moved, MAX_LAG)
    right[2] = rear - lag * (1 - t)
    right[1] = 0.05 * math.sin(math.pi * t) + (0.02 if moved > MAX_LAG and t == 0 else 0.0)
    push = step(action.startup - 5, action.startup, frame) * (1 - t)
    right[4] = 32 * push
    right[3] += 26 * push
    if spin:
        turn = math.radians(spin)
        for foot in (left, right):
            r, f = foot[0], foot[2]
            foot[0] = r * math.cos(turn) - f * math.sin(turn)
            foot[2] = r * math.sin(turn) + f * math.cos(turn)
            foot[3] += spin
    return tuple(left), tuple(right)


def _air_feet(action, frame, hips_up):
    """One knee up, the other leg trails; the legs change places against the cut."""
    swing = step(action.startup - 5, action.last_active + 2, frame)
    swing *= 1 - 0.5 * step(action.last_active + 6, action.total, frame)
    left = (-0.13, 0.42 - 0.22 * swing + hips_up, 0.24 - 0.42 * swing, 4.0, 18 + 34 * swing)
    right = (0.14, 0.2 + 0.2 * swing + hips_up, -0.3 + 0.46 * swing, -14.0, 58 - 36 * swing)
    return left, right


def _mix_feet(a, b, t):
    return tuple(tuple(x + (y - x) * t for x, y in zip(p, q)) for p, q in zip(a, b))


def specs(action):
    """One Spec per frame, 0 to Total."""
    count = action.total + 1
    weight = clamp(action.stagger / FULL_STAGGER, 0.45, 1.0)
    turns, spins = _turns(action)
    at = lambda function, lead: smooth([function(action, min(f + lead, action.total)) for f in range(count)], 1.3)
    chest_yaw, hips_yaw = at(_chest_yaw, CHEST_LEAD), at(_chest_yaw, HIPS_LEAD)
    chest_pitch, hips_pitch = at(_chest_pitch, CHEST_LEAD), at(_chest_pitch, HIPS_LEAD)
    result = []
    for f in range(count):
        spec = Spec()
        wind, drive = _phases(action, f + HIPS_LEAD - 1)
        spin = 0.0
        if spins:
            # Turning with the weapon: body and feet go round once, slightly ahead of the blade.
            first, last = turns[action.startup], turns[action.last_active]
            share = clamp((turns[min(f + 1, action.total)] - first) / (last - first))
            spin = -360.0 * share * (1 if last > first else -1)
        low = clamp((1.0 - action.grip_at(min(f + 1, action.total))[1]) / 0.3)
        spec.hips = (0.06 * wind * -math.copysign(1, chest_yaw[f]) if abs(chest_yaw[f]) > 5 else 0.0,
                     -0.05 - (0.07 * wind + 0.09 * drive) * weight - 0.08 * low,
                     (-0.07 * wind + 0.15 * drive) * weight)
        spec.hips_turn = (spin + 0.5 * hips_yaw[f], 0.3 * hips_pitch[f], 0.0)
        spec.chest_turn = (spin + chest_yaw[f], chest_pitch[f], -0.07 * chest_yaw[f])
        spec.head_turn = (spin + 0.25 * chest_yaw[f], 0.35 * chest_pitch[f], 0.0)
        spec.grip, spec.direction = action.grip_at(f), action.direction_at(f)
        if action.is_air:
            spec.hips = (spec.hips[0], 0.0, 0.5 * spec.hips[2])
            feet = _air_feet(action, f, 0.0)
            if action.is_plunge:
                landed = step(action.last_active - 1, action.last_active + 1, f)
                feet = _mix_feet(feet, _ground_feet(action, f, 0.0), landed)
                rise = step(action.last_active + 10, action.total, f)
                spec.hips = (0.0, -0.34 * landed * (1 - rise) - 0.05 * rise, spec.hips[2])
            spec.left_foot, spec.right_foot = feet
        else:
            spec.left_foot, spec.right_foot = _ground_feet(action, f, spin)
        result.append(spec)
    return result
