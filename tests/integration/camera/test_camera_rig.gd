extends GutTest
## Behaviour of the rig without obstacles, driven through update_rig().

const RIG_SCENE: PackedScene = preload("res://scenes/camera/camera_rig.tscn")

var rig: CameraRig
var camera: Camera3D
var target: Node3D
var service: TargetingService
var look: Vector2


func before_each() -> void:
	look = Vector2.ZERO
	target = Node3D.new()
	target.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child_autofree(target)
	service = TargetingService.new()
	add_child_autofree(service)
	rig = RIG_SCENE.instantiate()
	rig.target = target
	rig.targeting = service
	rig.look_provider = func(delta: float) -> Vector2: return look * delta
	add_child_autofree(rig)
	rig.set_process(false)
	camera = rig.get_node("Camera3D")


func _lock(position: Vector3, is_boss: bool) -> TargetPoint:
	var point := TargetPoint.new()
	point.is_boss = is_boss
	point.position = position
	add_child_autofree(point)
	service.toggle_lock(target.global_position, rig.view_origin(), rig.view_forward())
	assert_eq(service.locked_target(), point, "precondition: locked")
	return point


func _run(seconds: float, fps: int = 60) -> void:
	for frame: int in roundi(seconds * fps):
		rig.update_rig(1.0 / fps)


func test_default_view() -> void:
	rig.update_rig(1.0 / 60.0)
	assert_almost_eq(rig.view_origin(), Vector3(0.0, 1.5, 4.2), Vector3.ONE * 0.001)
	assert_almost_eq(rig.view_forward(), Vector3.FORWARD, Vector3.ONE * 0.0001)
	assert_almost_eq(camera.fov, 70.0, 0.001)
	assert_eq(camera.keep_aspect, Camera3D.KEEP_HEIGHT)


func test_fov_is_clamped() -> void:
	rig.set_fov(20.0)
	assert_almost_eq(camera.fov, 55.0, 0.001)
	rig.set_fov(120.0)
	assert_almost_eq(camera.fov, 90.0, 0.001)


func test_yaw_matches_the_movement_direction() -> void:
	var intent := PlayerIntent.new()
	intent.move = Vector2(0.0, 1.0)
	for degrees: int in range(-180, 180, 45):
		rig.set_view(deg_to_rad(degrees), 0.0)
		rig.snap()
		intent.view_yaw = rig.view_yaw()
		assert_almost_eq(intent.move_world(), -camera.global_basis.z, Vector3.ONE * 0.001, str(degrees))


func test_look_right_and_up() -> void:
	look = Vector2(1.0, 0.5)
	_run(0.5)
	assert_gt(rig.view_forward().x, 0.1, "x positive turns right")
	assert_gt(rig.view_forward().y, 0.1, "y positive looks up")


func test_pitch_is_limited() -> void:
	look = Vector2(0.0, 10.0)
	_run(1.0)
	assert_almost_eq(rig.view_pitch(), deg_to_rad(55.0), 0.0001)
	look = Vector2(0.0, -10.0)
	_run(1.0)
	assert_almost_eq(rig.view_pitch(), deg_to_rad(-60.0), 0.0001)


func test_distance_widens_smoothly_for_a_locked_boss() -> void:
	_run(0.1)
	var boss: TargetPoint = _lock(Vector3(0.0, 1.5, -8.0), true)
	var previous: float = rig.camera_distance()
	var largest: float = 0.0
	for frame: int in 120:
		rig.update_rig(1.0 / 60.0)
		largest = maxf(largest, rig.camera_distance() - previous)
		previous = rig.camera_distance()
	assert_almost_eq(rig.camera_distance(), 6.5, 0.01)
	assert_lte(largest, 6.0 / 60.0 + 0.0001, "no jump")
	boss.defeat()
	_run(2.0)
	assert_almost_eq(rig.camera_distance(), 4.2, 0.01)


func test_normal_target_keeps_the_distance() -> void:
	_run(0.1)
	_lock(Vector3(0.0, 1.5, -8.0), false)
	_run(1.0)
	assert_almost_eq(rig.camera_distance(), 4.2, 0.01)


func test_frame_rate_does_not_change_the_result() -> void:
	_run(0.1)
	_lock(Vector3(5.0, 3.0, -8.0), true)
	var positions: Array[Vector3] = []
	for fps: int in [30, 60, 240]:
		service.toggle_lock(Vector3.ZERO, rig.view_origin(), rig.view_forward())
		rig.set_view(0.0, 0.0)
		rig.snap()
		service.toggle_lock(Vector3.ZERO, rig.view_origin(), rig.view_forward())
		look = Vector2(0.4, 0.2)
		_run(0.3, fps)
		look = Vector2.ZERO
		_run(0.3, fps)
		positions.append(rig.view_origin())
	assert_almost_eq(positions[0], positions[2], Vector3.ONE * 0.05, "30 against 240")
	assert_almost_eq(positions[1], positions[2], Vector3.ONE * 0.05, "60 against 240")


func test_free_look_does_not_depend_on_the_frame_rate() -> void:
	for fps: int in [30, 60, 240]:
		rig.set_view(0.0, 0.0)
		look = Vector2(2.0, 0.5)
		_run(1.0, fps)
		assert_almost_eq(rig.view_yaw(), -2.0, 0.001, str(fps))
		assert_almost_eq(rig.view_pitch(), 0.5, 0.001, str(fps))


func test_view_never_rolls() -> void:
	_run(0.1)
	var point: TargetPoint = _lock(Vector3(0.0, 1.5, -5.0), true)
	var worst: float = 0.0
	for frame: int in 600:
		var time: float = frame / 60.0
		point.position = Vector3(sin(time * 3.0) * 4.0, 1.5 + sin(time * 5.0) * 8.0, cos(time * 2.0) * 4.0)
		look = Vector2(sin(time * 7.0), cos(time * 4.0)) * 3.0
		rig.update_rig(1.0 / 60.0)
		worst = maxf(worst, absf(camera.global_basis.x.y))
		assert_true(camera.global_transform.is_finite())
	assert_almost_eq(worst, 0.0, 0.0001)


func test_locked_view_does_not_spin_when_the_target_is_at_the_pivot_or_overhead() -> void:
	_run(0.1)
	var point: TargetPoint = _lock(Vector3(0.0, 1.5, -5.0), true)
	_run(1.0)
	var yaw: float = rig.view_yaw()
	for position: Vector3 in [Vector3(0.0, 1.5, 0.0), Vector3(0.0, 9.0, 0.0), Vector3(0.0, -6.0, 0.0)]:
		point.position = position
		_run(1.0)
		assert_almost_eq(rig.view_yaw(), yaw, 0.0001, str(position))


func test_snap_faces_the_locked_target_at_once() -> void:
	_run(0.1)
	_lock(Vector3(8.0, 1.5, -8.0), true)
	rig.snap()
	assert_almost_eq(rig.view_yaw(), -PI / 4.0, 0.001)
	assert_almost_eq(rig.camera_distance(), 6.5, 0.001)


func test_survives_a_freed_target_and_missing_wiring() -> void:
	var lost := Node3D.new()
	add_child(lost)
	rig.target = lost
	rig.targeting = null
	rig.look_provider = Callable()
	rig.update_rig(1.0 / 60.0)
	lost.free()
	var before: Vector3 = rig.view_origin()
	rig.update_rig(1.0 / 60.0)
	assert_eq(rig.view_origin(), before)


func test_ignores_the_transform_of_its_parent() -> void:
	target.rotation = Vector3(0.3, 1.0, 0.5)
	rig.reparent(target)
	rig.update_rig(1.0 / 60.0)
	assert_almost_eq(rig.view_origin(), Vector3(0.0, 1.5, 4.2), Vector3.ONE * 0.001)


func test_follows_the_interpolated_transform_in_real_frames() -> void:
	target.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	assert_true(target.is_physics_interpolated_and_enabled())
	assert_false(rig.is_physics_interpolated())
	target.reset_physics_interpolation()
	rig.set_process(true)
	for tick: int in 10:
		await get_tree().physics_frame
		target.position.x += 0.1
	await get_tree().process_frame
	rig.update_rig(0.0)
	var expected: float = target.get_global_transform_interpolated().origin.x
	assert_almost_eq(rig.pivot_position().x, expected, 0.0001)
	assert_gt(rig.pivot_position().x, 0.5)
