class_name ClipSampler extends Node3D
## Reads poses out of a character's clips, in the space of the actor (HitPathData: -Z forward, +X right).
## For tools and tests; the game uses the AnimationTree. Must be in the scene tree.

const SOCKET := &"weapon_r"
const ROOT := &"Root"

var clips: AnimationPlayer
var skeleton: Skeleton3D


## `model` is an instanced .glb, which looks along +Z (Asset Pipeline 4).
static func create(model: Node3D) -> ClipSampler:
	var sampler := ClipSampler.new()
	model.rotation = Vector3(0.0, PI, 0.0)
	sampler.add_child(model)
	sampler.clips = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	sampler.skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	return sampler


func frames_of(clip: StringName) -> float:
	return clips.get_animation(clip).length * CombatClock.FRAMES_PER_SECOND


## `frame` = elapsed frames, as in ActionRunner: 0 = before the first frame of the action.
func bone_at(clip: StringName, frame: float, bone: StringName) -> Transform3D:
	if clips.assigned_animation != clip:
		clips.play(clip)
		clips.pause()
	clips.seek(CombatClock.frames_to_seconds(frame), true)
	var pose: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(bone))
	return global_transform.affine_inverse() * skeleton.global_transform * pose


## The socket's place is the grip, its +Y axis the direction of the blade. A step of the root bone is left out, because
## in the game the code moves the actor.
func grip_at(clip: StringName, frame: float) -> Vector3:
	var step: Vector3 = bone_at(clip, frame, ROOT).origin - bone_at(clip, 0.0, ROOT).origin
	return bone_at(clip, frame, SOCKET).origin - step


func direction_at(clip: StringName, frame: float) -> Vector3:
	return bone_at(clip, frame, SOCKET).basis.y.normalized()


## Weapon path of a clip at the key frames of `like`, which also gives length, radius and handle.
func hit_path(clip: StringName, like: HitPathData) -> HitPathData:
	var path: HitPathData = like.duplicate() as HitPathData
	path.grips = PackedVector3Array()
	path.directions = PackedVector3Array()
	for frame: float in like.frames:
		path.grips.append(grip_at(clip, frame).snappedf(0.0001))
		path.directions.append(direction_at(clip, frame).snappedf(0.0001))
	return path


## Metres the root bone has moved forward after each frame. All zero for a clip in place.
func travel(clip: StringName) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	var start: float = bone_at(clip, 0.0, ROOT).origin.z
	for frame: int in roundi(frames_of(clip)) + 1:
		result.append(start - bone_at(clip, frame, ROOT).origin.z)
	return result
