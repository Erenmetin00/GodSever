"""Turns a compact description of a body into a full pose of the skeleton.

Descriptions use the actor's space in the order (right, up, forward), metres and degrees, so that they read like
stage directions. Weapon poses come in the space of HitPathData (x right, y up, z back).
"""
import math

from mathutils import Quaternion, Vector

import rig
from rig import X, Y, Z, turned

## Where the hands hold the handle, metres from the grip point towards the tip.
RIGHT_ON_HANDLE = 0.2
LEFT_ON_HANDLE = -0.07
## A handle lies diagonally across the palm: how far the wrist gives way towards the line of the forearm.
WRIST_SHARE = 0.55
WRIST_LIMIT = 48.0
## When forearm and handle are nearly in line, nothing says how the fist is turned around the handle. Then it stays as
## it was; this is the weight of the last frame against the forearm.
KEEP_FIST = 1.5
## The same for the elbow: below this sine between arm and pole the pole says less and less about the side it is on.
CLEAR_POLE = 0.4
MAX_ARM = (rig.UPPER_ARM + rig.LOWER_ARM) * 0.985
MAX_LEG = (rig.UPPER_LEG + rig.LOWER_LEG) * 0.985
HIPS_REST = rig.HEAD["Hips"]


def body(right, up, forward):
    return Vector((-right, -forward, up))


def path_space(value):
    """HitPathData -> Blender."""
    x, y, z = value
    return Vector((-x, z, y))


class Spec:
    """One moment. Every field has a neutral value, so clips only name what they move."""

    def __init__(self):
        self.hips = (0.0, -0.05, 0.0)       # offset from the rest place
        self.hips_turn = (0.0, 0.0, 0.0)    # yaw left, pitch forward, roll right
        self.chest_turn = (0.0, 4.0, 0.0)   # against the world, not against the hips
        self.head_turn = (0.0, 4.0, 0.0)
        # ball of the foot (right, up, forward), yaw left, heel lift
        self.left_foot = (-0.13, 0.0, 0.2, 8.0, 0.0)
        self.right_foot = (0.15, 0.0, -0.17, -38.0, 0.0)
        self.grip = (0.2, 0.95, -0.3)       # HitPathData space
        self.direction = (0.5, -0.35, -0.79)
        self.left_on = 1.0                  # 1 = left hand on the handle, 0 = free
        self.left_free = (-0.28, -0.03, 0.08)  # wrist when free, from the hips, turned with the chest
        self.tucked = False                 # feet are given from the hips and turn with them
        self.reach_fix = Vector((0, 0, 0))


class Solved:
    def __init__(self, pose, hand_gap, reach):
        self.pose = pose
        self.hand_gap = hand_gap    # metres between a holding hand and its place on the handle
        self.reach = reach          # vector the shoulders are missing


def _torso(pose, spec):
    pose.put("Root", Quaternion(), rig.HEAD["Root"])
    hips = turned(*spec.hips_turn)
    chest = turned(*spec.chest_turn)
    pose.put("Hips", hips, HIPS_REST + body(*spec.hips) + spec.reach_fix)
    pose.put("Spine", hips.slerp(chest, 0.35))
    pose.put("Chest", hips.slerp(chest, 0.7))
    pose.put("UpperChest", chest)
    head = turned(*spec.head_turn)
    pose.put("Neck", chest.slerp(head, 0.5))
    pose.put("Head", head)


class Memory:
    """What an arm did in the frame before, so that it never turns the long way round."""

    def __init__(self):
        self.fingers = {}
        self.twist = {}
        self.elbow = {}     # side the elbow was on, seen from the chest


def _hand_rotation(sign, handle, forearm, last):
    """The blade leaves the fist at the thumb. `handle` and `forearm` are unit vectors, `last` the fingers before."""
    fingers = forearm - handle * forearm.dot(handle)
    if last is not None:
        kept = last - handle * last.dot(handle)
        fingers += kept.normalized() * KEEP_FIST if kept.length > 1e-3 else kept
    if fingers.length < 1e-3:
        fingers = handle.orthogonal()
    fingers.normalize()
    square = fingers.copy()
    give = min(math.degrees(fingers.angle(forearm)) * WRIST_SHARE, WRIST_LIMIT)
    axis = fingers.cross(forearm)
    if axis.length > 1e-5:
        fingers = Quaternion(axis.normalized(), math.radians(give)) @ fingers
    return rig.between(X * sign, -Y, fingers, handle), fingers, square


def _elbow_pole(chest, sign, wrist, shoulder):
    height = (wrist.z - shoulder.z) / 0.45
    high = max(0.0, min(1.0, height + 0.4))
    low = X * sign * 0.55 + Y * 0.35 - Z * 0.75
    raised = X * sign * 0.95 - Y * 0.25 - Z * 0.25
    return chest @ low.lerp(raised, high)


def _steady_pole(pole, arm, last):
    """Without this the elbow jumps to the other side when the hand passes the pole. `arm` is a unit vector."""
    side = pole.normalized()
    side -= arm * side.dot(arm)
    if last is None or side.length >= CLEAR_POLE:
        return side
    kept = last - arm * last.dot(arm)
    if kept.length < 1e-3:
        return side
    return side + kept.normalized() * (CLEAR_POLE - side.length)


def _shoulder(pose, side, sign, target):
    """The collar bone goes a little way with the hand."""
    bone = side + "Shoulder"
    chest = pose.rotation["UpperChest"]
    start = pose.joint(bone)
    rest = chest @ (X * sign)
    wanted = (target - start).normalized()
    angle = rest.angle(wanted)
    share = min(angle * 0.3, math.radians(26)) / max(angle, 1e-4)
    turn = rest.rotation_difference(rest.lerp(wanted, 1.0).normalized())
    pose.put(bone, Quaternion().slerp(turn, share) @ chest, start)


def _twist(rotation, reference, axis, last):
    """Degrees of the turn around `axis` that leads from `reference` to `rotation`, near the angle of the last frame."""
    turn = rotation @ reference.inverted()
    angle = math.degrees(2 * math.atan2(Vector((turn.x, turn.y, turn.z)).dot(axis), turn.w))
    return angle - 360 * round((angle - last) / 360)


def _arm(pose, memory, side, sign, on_handle, handle, free, weight):
    """Returns (gap to the handle, vector missing at the shoulder)."""
    chest = pose.rotation["UpperChest"]
    forearm = (on_handle - pose.position["UpperChest"]).normalized()
    for _ in range(6):
        held, fingers, square = _hand_rotation(sign, handle, forearm, memory.fingers.get(side))
        palm = held @ -Z
        wrist = on_handle - fingers * rig.FIST_ALONG - palm * rig.FIST_PALM
        _shoulder(pose, side, sign, wrist if weight >= 1 else free.lerp(wrist, weight))
        shoulder = pose.joint(side + "UpperArm")
        target = free.lerp(wrist, weight)
        last = chest @ memory.elbow[side] if side in memory.elbow else None
        pole = _steady_pole(_elbow_pole(chest, sign, target, shoulder), (target - shoulder).normalized(), last)
        elbow, reached, hinge = rig.two_bone(shoulder, target, rig.UPPER_ARM, rig.LOWER_ARM, pole)
        forearm = (reached - elbow).normalized()
    rest_hinge = Z * sign
    upper = rig.between(X * sign, rest_hinge, elbow - shoulder, hinge)
    lower = rig.between(X * sign, rest_hinge, forearm, hinge)
    hand = lower.slerp(held, weight)
    pose.put(side + "UpperArm", upper, shoulder)
    twist = _twist(hand, lower, forearm, memory.twist.get(side, 0.0))
    memory.fingers[side], memory.twist[side] = square, twist
    memory.elbow[side] = chest.inverted() @ hinge.cross(reached - shoulder).normalized()
    # Half of the turn of the hand happens in the forearm, as with ulna and radius.
    pose.put(side + "LowerArm", Quaternion(forearm, math.radians(twist * 0.5)) @ lower, elbow)
    pose.put(side + "Hand", hand, reached)
    missing = target - shoulder
    excess = max(0.0, missing.length - MAX_ARM)
    fist = reached + hand @ (X * sign * rig.FIST_ALONG - Z * rig.FIST_PALM)
    return (fist - on_handle).length if weight >= 1 else 0.0, missing.normalized() * excess


def _leg(pose, side, foot, is_tucked):
    right, up, forward, yaw, lift = foot
    ball = body(right, up + 0.025, forward)
    flat = turned(yaw)
    if is_tucked:
        hips = pose.rotation["Hips"]
        ball = pose.position["Hips"] + hips @ body(right, up, forward)
        flat = hips @ flat
    rest = rig.HEAD[side + "Foot"] - rig.HEAD[side + "Toes"]
    hip = pose.joint(side + "UpperLeg")
    # A foot that would leave the ground because the leg is too short lifts its heel instead.
    while (ball + flat @ turned(0, lift) @ rest - hip).length > MAX_LEG and lift < 75:
        lift += 1.0
    ankle = ball + flat @ turned(0, lift) @ rest
    knee_way = (flat @ -Y) * 1.0 + pose.rotation["Hips"] @ (-Y) * 0.5
    knee, reached, hinge = rig.two_bone(hip, ankle, rig.UPPER_LEG, rig.LOWER_LEG, knee_way)
    pose.put(side + "UpperLeg", rig.between(-Z, -X, knee - hip, hinge), hip)
    pose.put(side + "LowerLeg", rig.between(-Z, -X, reached - knee, hinge), knee)
    pose.put(side + "Foot", flat @ turned(0, lift), reached)
    # Toes stay flat while the heel is up, up to the angle that toes allow.
    pose.put(side + "Toes", flat @ turned(0, max(0.0, lift - 50.0) if up < 0.02 else lift * 0.8))


def solve(spec, edge, memory):
    """`edge` = direction of the blade's edge, Blender space. Solve the frames of a clip in order with one Memory."""
    pose = rig.Pose()
    _torso(pose, spec)
    chest = pose.rotation["UpperChest"]
    grip = path_space(spec.grip)
    handle = path_space(spec.direction).normalized()
    free = pose.position["Hips"] + chest @ body(*spec.left_free)
    right = _arm(pose, memory, "Right", -1, grip + handle * RIGHT_ON_HANDLE, handle, grip, 1.0)
    left = _arm(pose, memory, "Left", 1, grip + handle * LEFT_ON_HANDLE, handle, free, spec.left_on)
    _leg(pose, "Left", spec.left_foot, spec.tucked)
    _leg(pose, "Right", spec.right_foot, spec.tucked)
    pose.follow("weapon_l", "back", "hip_l", "chest_fx", "lock_on")
    # The socket is exact even where a hand cannot follow: +Y along the blade, +X along the edge.
    pose.put("weapon_r", rig.between(-Y, X, handle, edge), grip)
    reach = (right[1] + left[1]) * 0.5 if right[1].length and left[1].length else right[1] + left[1]
    return Solved(pose, max(right[0], left[0]), reach)


def turn_edge(edge, direction, movement):
    """As WeaponView._turn_edge: the edge leads, and either edge will do."""
    across = movement - direction * movement.dot(direction)
    speed = across.length
    if speed >= 0.1:
        wanted = across / speed
        if wanted.dot(edge) < 0:
            wanted = -wanted
        edge = edge.lerp(wanted, 1.0 - math.exp(-speed * 1.5))
    side = edge - direction * edge.dot(direction)
    if side.length < 0.01:
        side = direction.cross(Z if abs(direction.z) < 0.9 else X)
    return side.normalized()
