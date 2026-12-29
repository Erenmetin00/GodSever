extends GutTest
## I-31: the turn to the next target after a kill takes at least 20f; a target chosen by hand keeps the quick turn.

const RIG_SCENE: PackedScene = preload("res://scenes/camera/camera_rig.tscn")

var rig: CameraRig
var service: TargetingService
var target: Node3D


func before_each() -> void:
	target = Node3D.new()
	target.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child_autofree(target)
	service = TargetingService.new()
	add_child_autofree(service)
	rig = RIG_SCENE.instantiate()
	rig.target = target
	rig.targeting = service
	add_child_autofree(rig)
	rig.set_process(false)
	rig.update_rig(1.0 / 60.0)


func _point(degrees: float, distance: float) -> TargetPoint:
	var point := TargetPoint.new()
	point.position = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(degrees)) * distance + Vector3.UP * 1.2
	add_child_autofree(point)
	return point


func _lock_first() -> TargetPoint:
	var first: TargetPoint = _point(0.0, 3.0)
	service.toggle_lock(Vector3.ZERO, rig.view_origin(), rig.view_forward())
	for frame: int in 180:
		rig.update_rig(1.0 / 60.0)
	assert_eq(service.locked_target(), first, "precondition")
	return first


## Frames at 60 fps until the steering is within half a degree of `degrees`. x = frames, y = largest speed in degrees per second.
func _turn_to(degrees: float, fps: int) -> Vector2:
	var fastest: float = 0.0
	for frame: int in fps * 3:
		var before: float = rig.view_yaw()
		rig.update_rig(1.0 / fps)
		fastest = maxf(fastest, rad_to_deg(absf(rig.view_yaw() - before)) * fps)
		if absf(rad_to_deg(rig.view_yaw()) - degrees) < 0.5:
			return Vector2((frame + 1) * 60.0 / fps, fastest)
	return Vector2(INF, fastest)


func test_turn_after_a_kill_takes_at_least_20_frames() -> void:
	for fps: int in [60, 120, 240]:
		for degrees: float in [35.0, -35.0]:
			var first: TargetPoint = _lock_first()
			var next: TargetPoint = _point(degrees, 5.0)
			first.defeat()
			assert_eq(service.locked_target(), next, "precondition: the lock moved on")
			var result: Vector2 = _turn_to(degrees, fps)
			gut.p("%d fps, %.0f degrees: %.1f frames, up to %.0f degrees/s" % [fps, degrees, result.x, result.y])
			assert_gte(result.x, 20.0)
			assert_lte(result.x, 40.0, "and it arrives")
			assert_lte(result.y, rig.config.stick_speed_deg)
			next.defeat()
			assert_null(service.locked_target())
			rig.set_view(0.0, 0.0)


func test_lock_ends_when_the_next_target_is_too_far_off() -> void:
	var first: TargetPoint = _lock_first()
	_point(100.0, 4.0)
	first.defeat()
	assert_null(service.locked_target())
	var forward: Vector3 = rig.view_forward()
	for frame: int in 60:
		rig.update_rig(1.0 / 60.0)
	assert_almost_eq(rig.view_forward(), forward, Vector3.ONE * 0.001, "the camera does not move")


func test_rig_tells_the_service_where_it_looks() -> void:
	rig.set_view(1.0, -0.2)
	rig.update_rig(1.0 / 60.0)
	assert_eq(service.view_direction, rig.view_forward())


func test_switching_by_hand_is_as_quick_as_before() -> void:
	_lock_first()
	_point(35.0, 5.0)
	service.switch_target(-1, rig.view_origin(), rig.view_forward())
	assert_false(service.is_handover())
	rig.update_rig(1.0 / 60.0)
	# 220 degrees per second is the limit of Phase 2 for this turn.
	assert_almost_eq(rad_to_deg(rig.view_yaw()), 220.0 / 60.0, 0.05)
