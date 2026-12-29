"""Skeleton HUM of Kael: joints in the T-pose, sockets, forward kinematics and two-bone IK.

Blender space: the figure looks along -Y, its left is +X, up is +Z. A pose is a head position plus a rotation
relative to the rest pose for every bone, both in the space of the figure, so bone rolls never matter.
"""
import math

import bpy
from mathutils import Matrix, Quaternion, Vector

HEIGHT = 1.85
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def _arm(side, s):
    return [
        (side + "Shoulder", "UpperChest", (0.03 * s, 0, 1.475), (0.185 * s, 0, 1.485)),
        (side + "UpperArm", side + "Shoulder", (0.185 * s, 0, 1.485), (0.49 * s, 0, 1.485)),
        (side + "LowerArm", side + "UpperArm", (0.49 * s, 0, 1.485), (0.76 * s, 0, 1.485)),
        (side + "Hand", side + "LowerArm", (0.76 * s, 0, 1.485), (0.94 * s, 0, 1.485)),
    ]


def _leg(side, s):
    return [
        (side + "UpperLeg", "Hips", (0.10 * s, 0, 0.95), (0.10 * s, 0, 0.51)),
        (side + "LowerLeg", side + "UpperLeg", (0.10 * s, 0, 0.51), (0.10 * s, 0, 0.09)),
        (side + "Foot", side + "LowerLeg", (0.10 * s, 0, 0.09), (0.10 * s, -0.14, 0.025)),
        (side + "Toes", side + "Foot", (0.10 * s, -0.14, 0.025), (0.10 * s, -0.21, 0.025)),
    ]


# name, parent, head, tail. Names of Godot's SkeletonProfileHumanoid.
BONES = [
    ("Root", None, (0, 0, 0), (0, 0, 0.12)),
    ("Hips", "Root", (0, 0, 0.98), (0, 0, 1.08)),
    ("Spine", "Hips", (0, 0, 1.08), (0, 0, 1.21)),
    ("Chest", "Spine", (0, 0, 1.21), (0, 0, 1.34)),
    ("UpperChest", "Chest", (0, 0, 1.34), (0, 0, 1.52)),
    ("Neck", "UpperChest", (0, 0, 1.52), (0, 0, 1.61)),
    ("Head", "Neck", (0, 0, 1.61), (0, 0, HEIGHT)),
] + _arm("Left", 1) + _arm("Right", -1) + _leg("Left", 1) + _leg("Right", -1)

# Do not deform. The +Y axis of weapon_r and weapon_l is the direction of the blade.
SOCKETS = [
    ("weapon_r", "RightHand", (-0.84, 0, 1.455), (-0.84, -0.2, 1.455)),
    ("weapon_l", "LeftHand", (0.84, 0, 1.455), (0.84, -0.2, 1.455)),
    ("back", "UpperChest", (0, 0.17, 1.40), (0, 0.17, 1.25)),
    ("hip_l", "Hips", (0.17, 0, 1.0), (0.17, 0.15, 0.95)),
    ("chest_fx", "UpperChest", (0, -0.16, 1.40), (0, -0.26, 1.40)),
    ("lock_on", "Chest", (0, 0, 1.25), (0, 0, 1.35)),
]

ALL = BONES + SOCKETS
PARENT = {name: parent for name, parent, _, _ in ALL}
HEAD = {name: Vector(head) for name, _, head, _ in ALL}
UPPER_ARM = 0.305
LOWER_ARM = 0.27
UPPER_LEG = 0.44
LOWER_LEG = 0.42
## Middle of the closed fist, seen from the wrist: along the fingers and towards the palm.
FIST_ALONG = 0.08
FIST_PALM = 0.035


def build_armature(name):
    data = bpy.data.armatures.new("HUM")
    rig = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for bone_name, parent, head, tail in ALL:
        bone = data.edit_bones.new(bone_name)
        bone.head, bone.tail = head, tail
        bone.use_deform = bone_name not in {socket[0] for socket in SOCKETS} and bone_name != "Root"
        if parent:
            bone.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    for bone in rig.pose.bones:
        bone.rotation_mode = "QUATERNION"
    return rig


def turned(yaw=0.0, pitch=0.0, roll=0.0):
    """Degrees: yaw to the left, pitch forward, roll to the right. Roll first, then pitch, then yaw."""
    return (Quaternion(Z, math.radians(yaw)) @ Quaternion(X, math.radians(pitch))
            @ Quaternion(Y, math.radians(-roll)))


def frame_of(first, second):
    """Orthonormal matrix with `first` as x axis and `second` as near as possible to the y axis."""
    a = first.normalized()
    b = (second - a * second.dot(a)).normalized()
    return Matrix((a, b, a.cross(b))).transposed()


def between(rest_first, rest_second, first, second):
    return (frame_of(first, second) @ frame_of(rest_first, rest_second).transposed()).to_quaternion()


class Pose:
    def __init__(self):
        self.position = {}
        self.rotation = {}

    def put(self, bone, rotation, position=None):
        """Without a position the bone hangs where its parent holds it."""
        self.rotation[bone] = rotation
        self.position[bone] = self.joint(bone) if position is None else position

    def joint(self, bone):
        parent = PARENT[bone]
        return self.position[parent] + self.rotation[parent] @ (HEAD[bone] - HEAD[parent])

    def follow(self, *bones):
        for bone in bones:
            self.put(bone, self.rotation[PARENT[bone]])


def two_bone(start, target, upper, lower, pole):
    """Middle joint, reached end and hinge axis. `pole` = where the elbow or knee points."""
    way = target - start
    distance = max(min(way.length, (upper + lower) * 0.998), abs(upper - lower) + 0.02)
    along = way.normalized()
    side = pole - along * pole.dot(along)
    side = side.normalized() if side.length > 1e-4 else along.orthogonal().normalized()
    cosine = (upper * upper + distance * distance - lower * lower) / (2 * upper * distance)
    lift = upper * math.sqrt(max(0.0, 1.0 - cosine * cosine))
    middle = start + along * (upper * cosine) + side * lift
    return middle, start + along * distance, along.cross(side)
