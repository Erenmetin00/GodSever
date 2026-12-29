"""Reads the frame data and weapon paths of our ActionData .tres files. Text only, no Godot needed."""
import math
import re
from pathlib import Path

NUMBER = re.compile(r"-?\d+(?:\.\d+)?(?:e-?\d+)?")
WEAPON_FOLDER = Path("data/weapons/greatsword")


def _numbers(text, name):
    found = re.search(rf"(?m)^{name} = \w+\((.*)\)$", text)
    # The class name (PackedVector3Array) is outside the bracket, so its digit is not read.
    return [float(value) for value in NUMBER.findall(found.group(1))] if found else []


def _value(text, name, default=0.0):
    found = re.search(rf"(?m)^{name} = (\S+)$", text)
    return default if found is None else found.group(1)


def _triples(values):
    return [tuple(values[i:i + 3]) for i in range(0, len(values), 3)]


class Action:
    """Same names and rules as src/combat/actions/action_data.gd and hits/hit_path_data.gd."""

    def __init__(self, file):
        text = file.read_text(encoding="utf-8")
        self.slot = file.stem.removeprefix("attack_gs_")
        self.startup = int(_value(text, "startup_frames"))
        self.active = int(_value(text, "active_frames"))
        self.recovery = int(_value(text, "recovery_frames"))
        self.is_air = _value(text, "is_air", "false") == "true"
        self.is_plunge = _value(text, "is_plunge", "false") == "true"
        self.absorb_last = int(_value(text, "absorb_last_frame", 0))
        self.stagger = max([float(value) for value in re.findall(r"(?m)^stagger = (\S+)$", text)] or [0.0])
        # Elapsed frames when the first hit begins. Weapon arts stand a while in their Active phase before they strike.
        self.strike = min([int(value) for value in re.findall(r"(?m)^first_frame = (\d+)$", text)]) - 1
        flat = _numbers(text, "motion_keys")
        self.motion_keys = list(zip(flat[0::2], flat[1::2]))
        self.frames = _numbers(text, "frames")
        self.grips = _triples(_numbers(text, "grips"))
        self.directions = _triples(_numbers(text, "directions"))
        assert len(self.frames) == len(self.grips) == len(self.directions) > 1, file

    @property
    def total(self):
        return self.startup + self.active + self.recovery

    @property
    def last_active(self):
        return self.startup + self.active

    def _span(self, frame):
        if frame <= self.frames[0]:
            return 0, 0, 0.0
        for i in range(1, len(self.frames)):
            if frame < self.frames[i]:
                before = self.frames[i - 1]
                return i - 1, i, (frame - before) / (self.frames[i] - before)
        return len(self.frames) - 1, len(self.frames) - 1, 0.0

    def grip_at(self, frame):
        i, j, t = self._span(frame)
        return tuple(a + (b - a) * t for a, b in zip(self.grips[i], self.grips[j]))

    def direction_at(self, frame):
        i, j, t = self._span(frame)
        a, b = self.directions[i], self.directions[j]
        angle = math.acos(max(-1.0, min(1.0, sum(x * y for x, y in zip(a, b)))))
        if angle < 1e-5:
            return a
        wa, wb = math.sin((1 - t) * angle), math.sin(t * angle)
        value = [x * wa + y * wb for x, y in zip(a, b)]
        length = math.sqrt(sum(x * x for x in value))
        return tuple(x / length for x in value)

    def motion_at(self, frame):
        if not self.motion_keys:
            return 0.0
        for (x0, y0), (x1, y1) in zip(self.motion_keys, self.motion_keys[1:]):
            if frame < x1:
                t = max(0.0, min(1.0, (frame - x0) / (x1 - x0)))
                return y0 + (y1 - y0) * t * t * (3 - 2 * t)
        return self.motion_keys[-1][1]


def load_actions(project):
    files = sorted((Path(project) / WEAPON_FOLDER).glob("attack_gs_*.tres"))
    assert files, "no attack data below %s" % project
    return {action.slot: action for action in map(Action, files)}
