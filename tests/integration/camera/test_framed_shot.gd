extends GutTest
## Framed view for Sever: shows both, can be stopped at any time, never leaves free space.

const RIG_SCENE: PackedScene = preload("res://scenes/camera/camera_rig.tscn")
const DELTA: float = 1.0 / 60.0

var rig: CameraRig
var camera: Camera3D
var kael: Node3D
var victim: Node3D


func before_each() -> void:
	kael = _actor(Vector3.ZERO)
	victim = _actor(Vector3(0.0, 0.0, -2.0))
	rig = RIG_SCENE.instantiate()
	rig.target = kael
	add_child_autofree(rig)
	rig.set_process(false)
	camera = rig.get_node("Camera3D")
	rig.set_view(0.0, -0.2)
	rig.update_rig(DELTA)


func _actor(at: Vector3) -> Node3D:
	var actor := Node3D.new()
	actor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	actor.position = at
	add_child_autofree(actor)
	return actor


func _run(frames: int) -> void:
	for frame: int in frames:
		rig.update_rig(DELTA)


## Angle between the view and the line from Kael to the victim: 0 = along it, 90 = exactly from the side.
func _side_deg() -> float:
	return rad_to_deg(TargetScoring.ground_angle(rig.view_forward(), victim.position - kael.position))


func _on_screen(position: Vector3) -> Vector2:
	var local: Vector3 = camera.global_transform.affine_inverse() * position
	assert_lt(local.z, 0.0, "in front of the camera")
	return (Vector2(local.x / TargetScoring.REFERENCE_ASPECT, local.y) / -local.z / tan(deg_to_rad(camera.fov) * 0.5)).abs()


func test_shows_both_from_the_side_from_every_view() -> void:
	for degrees: int in range(0, 360, 30):
		rig.set_view(deg_to_rad(degrees), -0.2)
		rig.snap()
		rig.shot.start(kael, victim)
		_run(60)
		assert_true(rig.shot.is_running())
		assert_between(_side_deg(), 55.0, 125.0, str(degrees))
		for actor: Node3D in [kael, victim]:
			for height: float in [0.1, 1.8]:
				var place: Vector2 = _on_screen(actor.position + Vector3.UP * height)
				assert_lt(maxf(place.x, place.y), 0.95, "view %d, height %s" % [degrees, height])
		rig.shot.stop()


func test_afterwards_the_view_is_exactly_the_one_before() -> void:
	var before: Transform3D = camera.global_transform
	rig.shot.start(kael, victim)
	_run(75)
	assert_gt(before.origin.distance_to(camera.global_position), 1.0)
	rig.shot.stop()
	_run(90)
	assert_almost_eq(camera.global_position, before.origin, Vector3.ONE * 0.001)
	assert_almost_eq(rig.view_forward(), -before.basis.z, Vector3.ONE * 0.001)


func test_can_be_stopped_at_any_frame_without_a_jump() -> void:
	for stop_at: int in [1, 5, 10, 16, 30, 60]:
		rig.set_view(0.0, -0.2)
		rig.snap()
		rig.shot.start(kael, victim)
		var before: Transform3D = camera.global_transform
		var furthest: float = 0.0
		var widest: float = 0.0
		for frame: int in 120:
			if frame == stop_at:
				rig.shot.stop()
				rig.shot.stop()
			rig.update_rig(DELTA)
			furthest = maxf(furthest, before.origin.distance_to(camera.global_position))
			widest = maxf(widest, rad_to_deg(before.basis.z.angle_to(camera.global_basis.z)))
			before = camera.global_transform
			assert_almost_eq(camera.global_basis.x.y, 0.0, 0.0001, "roll")
		assert_lt(furthest, 0.45, "stopped at %d" % stop_at)
		assert_lt(widest, 7.0, "stopped at %d" % stop_at)


func test_reduced_camera_motion() -> void:
	var before: Transform3D = camera.global_transform
	rig.shot.motion = 0.0
	rig.shot.start(kael, victim)
	_run(60)
	assert_false(rig.shot.is_running())
	assert_eq(camera.global_transform, before, "0 = the camera does not take part")
	rig.shot.motion = 0.5
	rig.shot.start(kael, victim)
	_run(60)
	assert_almost_eq(rad_to_deg(before.basis.z.angle_to(camera.global_basis.z)), 30.0, 3.0, "0.5 = half of the 60 degrees")


func test_look_input_during_the_shot_is_dropped() -> void:
	rig.look_provider = func(_delta: float) -> Vector2: return Vector2(0.05, 0.02)
	rig.shot.start(kael, victim)
	_run(30)
	assert_almost_eq(rig.view_yaw(), 0.0, 0.0001)
	rig.shot.stop()
	_run(10)
	assert_lt(rig.view_yaw(), -0.1, "back in the player's hands at once")


func test_ends_by_itself_when_someone_vanishes_or_nobody_stops_it() -> void:
	var lost := Node3D.new()
	lost.position = Vector3(0.0, 0.0, -2.0)
	add_child(lost)
	rig.shot.start(kael, lost)
	_run(20)
	lost.free()
	_run(1)
	assert_false(rig.shot.is_running())
	rig.shot.start(kael, null)
	assert_false(rig.shot.is_running())
	rig.shot.start(kael, victim)
	_run(182)
	assert_false(rig.shot.is_running())


func test_teleport_ends_it_at_once() -> void:
	var before: Transform3D = camera.global_transform
	rig.shot.start(kael, victim)
	_run(40)
	rig.snap()
	assert_eq(camera.global_transform, before)


func test_a_second_shot_glides_over() -> void:
	var other: Node3D = _actor(Vector3(2.0, 0.0, 0.0))
	rig.shot.start(kael, victim)
	_run(40)
	rig.shot.stop()
	_run(3)
	rig.shot.start(kael, other)
	var before: Transform3D = camera.global_transform
	for frame: int in 60:
		rig.update_rig(DELTA)
		assert_lt(before.origin.distance_to(camera.global_position), 0.6)
		before = camera.global_transform
