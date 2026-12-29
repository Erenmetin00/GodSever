"""Builds the G1 Kael (skeleton HUM, blocking mesh, all clips) and exports one .glb. Blocking, not finished art.

Run:  blender --background --factory-startup --python tools/blender/make_kael.py -- <project folder> <output.glb>
Attack clips are derived from data/weapons/greatsword/*.tres. Run again after a HitPathData, a motion curve or frame
data changed; tests/integration/animation reports clips that no longer match.
"""
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent / "kael"))
sys.dont_write_bytecode = True

import attacks  # noqa: E402
import clips  # noqa: E402
import figure  # noqa: E402
import rig as skeleton  # noqa: E402
import solver  # noqa: E402
from curves import smooth  # noqa: E402
from mathutils import Vector  # noqa: E402
from slim_glb import slim  # noqa: E402
from tres_data import load_actions  # noqa: E402

FPS = 60
## Hands may miss the handle by this much before the script complains, metres.
GAP_LIMIT = 0.04
## Only these bones leave their joints.
MOVING = ("Hips", "weapon_r")


def edges(specs):
    """Direction of the blade's edge per frame, as the game shows it."""
    tips, edge, result = [], Vector((0, 0, 1)), []
    for spec in specs:
        tips.append(solver.path_space(spec.grip) + solver.path_space(spec.direction) * 2.4)
    for i, spec in enumerate(specs):
        movement = (tips[min(i + 1, len(tips) - 1)] - tips[max(i - 1, 0)]) * 0.5
        edge = solver.turn_edge(edge, solver.path_space(spec.direction).normalized(), movement)
        result.append(edge)
    return result


def solve(specs, is_attack):
    """An attack must hold the weapon where HitPathData has it, so the body leans after hands that are out of reach.
    Everywhere else the weapon comes to the hands."""
    blade = edges(specs)
    for _ in range(4):
        missing = [solver.solve(spec, edge).reach for spec, edge in zip(specs, blade)]
        columns = [smooth([value[k] for value in missing], 1.2) for k in range(3)]
        for i, spec in enumerate(specs):
            fix = Vector(column[i] for column in columns)
            if is_attack:
                fix = spec.reach_fix + fix
                fix.z = min(fix.z, 0.04)
                spec.reach_fix = fix if fix.length < 0.3 else fix.normalized() * 0.3
            else:
                spec.grip = tuple(Vector(spec.grip) - Vector((-fix.x, fix.z, fix.y)))
    return [solver.solve(spec, edge) for spec, edge in zip(specs, blade)]


def bake(rig, name, solved):
    """One key per frame, frame 0 = before the first action frame."""
    action = bpy.data.actions.new(name)
    slot = action.slots.new(id_type="OBJECT", name=rig.name)
    bag = action.layers.new("Layer").strips.new(type="KEYFRAME").channelbag(slot, ensure=True)
    count = len(solved)
    for bone, parent, _, _ in skeleton.ALL:
        rest = rig.data.bones[bone].matrix_local
        local_rest = rig.data.bones[parent].matrix_local.inverted() @ rest if parent else rest
        turns, places, last = [], [], None
        for frame in solved:
            matrix = _placed(rest, frame.pose, bone)
            if parent:
                matrix = _placed(rig.data.bones[parent].matrix_local, frame.pose, parent).inverted() @ matrix
            place, turn, _ = (local_rest.inverted() @ matrix).decompose()
            if last is not None and turn.dot(last) < 0:
                turn.negate()
            last = turn
            turns.append(turn)
            places.append(place)
        _curves(bag, bone, "rotation_quaternion", turns, count)
        if bone in MOVING:
            _curves(bag, bone, "location", places, count)
    action.use_frame_range = True
    action.frame_start, action.frame_end = 0, count - 1
    track = rig.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, 0, action)
    strip.action_slot = slot
    track.mute = True


def _placed(rest, pose, bone):
    matrix = (pose.rotation[bone].to_matrix() @ rest.to_3x3()).to_4x4()
    matrix.translation = pose.position[bone]
    return matrix


def _curves(bag, bone, channel, values, count):
    for index in range(len(values[0])):
        curve = bag.fcurves.new('pose.bones["%s"].%s' % (bone, channel), index=index, group_name=bone)
        curve.keyframe_points.add(count)
        flat = [number for frame, value in enumerate(values) for number in (frame, value[index])]
        curve.keyframe_points.foreach_set("co", flat)
        curve.keyframe_points.foreach_set("interpolation", [1] * count)  # linear
        curve.update()


def all_clips(actions):
    """Name -> (specs, whether HitPathData fixes the weapon)."""
    result = {name: (clips.specs(table), False) for name, table in clips.CLIPS.items()}
    # The pose the engine blends from; additive clips are differences to it.
    result["RESET"] = (result["kael_loco_idle_loop"][0][:2], False)
    for slot, action in actions.items():
        result["kael_gs_" + slot] = (attacks.specs(action), True)
    source = actions.get("hc", actions["h"])
    # The hold was the first 20 frames of Condemn, so its release goes on from there (plan, I-20).
    held = 20 if source.slot == "hc" else source.startup - 4
    result["kael_gs_charge_hold_loop"] = (clips.charge_hold(attacks.specs(source)[held]), True)
    return result


def main():
    project, output = sys.argv[sys.argv.index("--") + 1:][:2]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    rig = skeleton.build_armature("SK_kael")
    triangles = figure.build_mesh(rig)
    rig.animation_data_create()
    for name, (specs, is_attack) in sorted(all_clips(load_actions(project)).items()):
        solved = solve(specs, is_attack)
        bake(rig, name, solved)
        worst = max(range(len(solved)), key=lambda i: solved[i].hand_gap)
        gap = solved[worst].hand_gap
        print("CLIP %-28s %3d frames, hands off the handle at most %4.1f cm (frame %d)%s" % (
            name, len(solved) - 1, gap * 100, worst, "  CHECK" if gap > GAP_LIMIT else ""))
    bpy.ops.export_scene.gltf(
        filepath=output, export_format="GLB", export_yup=True, export_animations=True,
        export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_frame_step=1,
        export_optimize_animation_size=False, export_def_bones=False, export_skins=True, export_morph=False,
        export_extras=False, export_cameras=False, export_lights=False)
    slim(output, MOVING)
    print("EXPORTED %s, %d triangles, %d bones" % (output, triangles, len(rig.data.bones)))


main()
