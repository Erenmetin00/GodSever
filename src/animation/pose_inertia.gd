class_name PoseInertia extends SkeletonModifier3D
## Hides cuts between clips. The new clip plays from its first frame at once, and what was different in the old pose
## fades out on top of it. So a cancel answers in the same frame, and a third clip in the middle of a blend cannot pop.

## Bone that also moves; all others only turn.
const MOVING_BONE := &"Hips"

var _length: float = 0.0
var _age: float = 0.0
var _wants_capture: bool = false
var _turns: Array[Quaternion] = []
var _shift: Vector3
var _shown: Array[Quaternion] = []
var _shown_place: Vector3
var _moving: int = -1


## Call before the pose of the new clip is set. `frames` in the actor's time.
func start(frames: float) -> void:
	_length = frames
	_age = 0.0
	_wants_capture = true


func advance(frames: float) -> void:
	_age += frames


## Forgets the old pose, for teleports and respawns.
func stop() -> void:
	_length = 0.0
	_wants_capture = false


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return
	if _shown.size() != skeleton.get_bone_count():
		_moving = skeleton.find_bone(MOVING_BONE)
		_wants_capture = false
		_length = 0.0
		_remember(skeleton)
	if _wants_capture:
		_capture(skeleton)
	if _age < _length:
		_apply(skeleton, 1.0 - smoothstep(0.0, _length, _age))
	_remember(skeleton)


func _capture(skeleton: Skeleton3D) -> void:
	_wants_capture = false
	_turns.resize(_shown.size())
	for bone: int in _shown.size():
		_turns[bone] = skeleton.get_bone_pose_rotation(bone).inverse() * _shown[bone]
	if _moving >= 0:
		_shift = _shown_place - skeleton.get_bone_pose_position(_moving)


func _apply(skeleton: Skeleton3D, weight: float) -> void:
	for bone: int in _turns.size():
		skeleton.set_bone_pose_rotation(bone,
				skeleton.get_bone_pose_rotation(bone) * Quaternion.IDENTITY.slerp(_turns[bone], weight))
	if _moving >= 0:
		skeleton.set_bone_pose_position(_moving, skeleton.get_bone_pose_position(_moving) + _shift * weight)


func _remember(skeleton: Skeleton3D) -> void:
	_shown.resize(skeleton.get_bone_count())
	for bone: int in _shown.size():
		_shown[bone] = skeleton.get_bone_pose_rotation(bone)
	if _moving >= 0:
		_shown_place = skeleton.get_bone_pose_position(_moving)
