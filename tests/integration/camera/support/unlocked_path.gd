class_name UnlockedPath extends RefCounted
## A fixed walk through the camera course without a lock: turning, stairs, plain jumps, walls, pillars.
## The owner approved how the camera behaves here, so its path is compared with a recording of Phase 2.

const DELTA: float = 1.0 / 60.0
const SAMPLE_EVERY: int = 4
const OPEN_FRAMES: int = 480
const FRAMES_PER_PLACE: int = 144
const PLACES: Array[StringName] = [
	&"wall_behind", &"corner", &"corridor", &"low_ceiling", &"pillar", &"stairs", &"ledge",
	&"doorway", &"colonnade", &"rubble",
]


## Camera position, view direction, field of view and distance of every fourth frame.
static func record(rig: CameraRig, target: Node3D, course: CameraCourse) -> Array[PackedFloat64Array]:
	var samples: Array[PackedFloat64Array] = []
	var start: Vector3 = _place(course, &"open_field")
	rig.set_view(0.4, -0.2)
	target.global_position = start
	rig.snap()
	for frame: int in OPEN_FRAMES:
		target.global_position = start + _open_offset(frame)
		rig.look_provider = _look.bind(frame)
		_step(rig, frame, samples)
	for name: StringName in PLACES:
		var at: Vector3 = _place(course, name)
		target.global_position = at
		rig.set_view(0.0, -0.1)
		rig.snap()
		for frame: int in FRAMES_PER_PLACE:
			var angle: float = frame * DELTA * 2.0
			target.global_position = at + Vector3(sin(angle), 0.0, 1.0 - cos(angle)) * 0.4
			rig.look_provider = _look_around.bind(frame)
			_step(rig, frame, samples)
	return samples


static func _step(rig: CameraRig, frame: int, samples: Array[PackedFloat64Array]) -> void:
	rig.update_rig(DELTA)
	if frame % SAMPLE_EVERY != 0:
		return
	var eye: Vector3 = rig.view_origin()
	var forward: Vector3 = rig.view_forward()
	var camera: Camera3D = rig.get_node("Camera3D")
	samples.append(PackedFloat64Array([
			eye.x, eye.y, eye.z, forward.x, forward.y, forward.z, camera.fov, rig.camera_distance()]))


## Runs a wide curve at full speed; steps of a stair in the second quarter, jumps in the third.
static func _open_offset(frame: int) -> Vector3:
	var angle: float = frame * DELTA * 2.0
	var offset := Vector3(sin(angle), 0.0, 1.0 - cos(angle)) * 3.0
	if frame >= 120 and frame < 240:
		offset.y = floorf((frame - 120) / 10.0) * 0.17
	elif frame >= 240 and frame < 360:
		var time: float = (frame - 240) % 48 * DELTA
		offset.y = maxf(8.0 * time - 10.0 * time * time, 0.0)
	return offset


static func _look(_delta: float, frame: int) -> Vector2:
	return Vector2(sin(frame * 0.03) * 0.03, cos(frame * 0.05) * 0.01)


static func _look_around(_delta: float, frame: int) -> Vector2:
	return Vector2(deg_to_rad(5.0), cos(frame * 0.05) * 0.01)


static func _place(course: CameraCourse, name: StringName) -> Vector3:
	return (course.get_node("Points/" + name) as Marker3D).global_position
