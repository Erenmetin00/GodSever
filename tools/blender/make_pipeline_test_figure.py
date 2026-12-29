"""Builds a G0 test figure (skeleton, skin weights, animation, facing arrow) and exports it as .glb.

Run: blender --background --factory-startup --python make_pipeline_test_figure.py -- <output.glb>
This is a pipeline check, not artwork.
"""
import math
import sys

import bpy

HEIGHT = 1.85
FPS = 60
CLIP = "kael_test_wave"
CLIP_FRAMES = 60

# name, parent, head (x, z), tail (x, z), half thickness. Blender faces -Y, which glTF turns into Godot's +Z.
BONES = [
    ("Hips", None, (0, 0.95), (0, 1.10), 0.16),
    ("Spine", "Hips", (0, 1.10), (0, 1.50), 0.17),
    ("Head", "Spine", (0, 1.58), (0, HEIGHT), 0.11),
    ("LeftUpperLeg", "Hips", (0.11, 0.95), (0.11, 0.50), 0.08),
    ("LeftLowerLeg", "LeftUpperLeg", (0.11, 0.50), (0.11, 0.0), 0.07),
    ("RightUpperLeg", "Hips", (-0.11, 0.95), (-0.11, 0.50), 0.08),
    ("RightLowerLeg", "RightUpperLeg", (-0.11, 0.50), (-0.11, 0.0), 0.07),
    ("LeftUpperArm", "Spine", (0.22, 1.46), (0.22, 1.18), 0.055),
    ("LeftLowerArm", "LeftUpperArm", (0.22, 1.18), (0.22, 0.88), 0.05),
    ("RightUpperArm", "Spine", (-0.22, 1.46), (-0.22, 1.18), 0.055),
    ("RightLowerArm", "RightUpperArm", (-0.22, 1.18), (-0.22, 0.88), 0.05),
]


def build_armature():
    data = bpy.data.armatures.new("Skeleton")
    rig = bpy.data.objects.new("SK_pipeline_test", data)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, parent, head, tail, _ in BONES:
        bone = data.edit_bones.new(name)
        bone.head = (head[0], 0, head[1])
        bone.tail = (tail[0], 0, tail[1])
        if parent:
            bone.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def box(low, high):
    (x0, y0, z0), (x1, y1, z1) = low, high
    verts = [(x, y, z) for z in (z0, z1) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]
    faces = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return verts, faces


def build_mesh(rig):
    verts, faces, groups = [], [], {}
    parts = []
    for name, _, head, tail, r in BONES:
        low = (head[0] - r, -r * 0.7, min(head[1], tail[1]))
        high = (head[0] + r, r * 0.7, max(head[1], tail[1]))
        parts.append((name, box(low, high)))
    parts.append(("Spine", box((-0.03, -0.60, 1.27), (0.03, -0.12, 1.33))))  # arrow: forward = -Y
    for bone, (part_verts, part_faces) in parts:
        base = len(verts)
        verts += part_verts
        faces += [tuple(base + i for i in face) for face in part_faces]
        groups.setdefault(bone, []).extend(range(base, base + len(part_verts)))
    mesh = bpy.data.meshes.new("pipeline_test")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(bpy.data.materials.new("M_test"))
    body = bpy.data.objects.new("SM_pipeline_test", mesh)
    bpy.context.collection.objects.link(body)
    for bone, indices in groups.items():
        body.vertex_groups.new(name=bone).add(indices, 1.0, "REPLACE")
    body.modifiers.new("Armature", "ARMATURE").object = rig
    body.parent = rig


def animate(rig):
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.frame_start, scene.frame_end = 0, CLIP_FRAMES
    arm = rig.pose.bones["LeftUpperArm"]
    arm.rotation_mode = "XYZ"
    for frame, angle in ((0, 0), (CLIP_FRAMES // 2, 120), (CLIP_FRAMES, 0)):
        arm.rotation_euler = (math.radians(angle), 0, 0)
        arm.keyframe_insert("rotation_euler", frame=frame)
    rig.animation_data.action.name = CLIP


bpy.ops.wm.read_factory_settings(use_empty=True)
figure = build_armature()
build_mesh(figure)
animate(figure)
output = sys.argv[sys.argv.index("--") + 1]
bpy.ops.export_scene.gltf(filepath=output, export_format="GLB", export_yup=True, export_animations=True)
print("EXPORTED", output)
