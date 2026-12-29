extends GutTest
## Needs a world for the sight checks. Player at the origin, camera 4 m behind him looking along -Z.

const VIEW_ORIGIN := Vector3(0.0, 1.5, 4.0)
const VIEW := Vector3.FORWARD

var config: CameraConfig
var service: TargetingService


func before_each() -> void:
	config = (load("res://data/camera/camera_config.tres") as CameraConfig).duplicate()
	service = TargetingService.new()
	service.config = config
	add_child_autofree(service)
	watch_signals(service)


func _point(position: Vector3) -> TargetPoint:
	var point := TargetPoint.new()
	point.position = position
	add_child_autofree(point)
	return point


func _wall(position: Vector3, size: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.collision_layer = 1 | 1 << 4
	wall.position = position
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	wall.add_child(collision)
	add_child_autofree(wall)
	return wall


func _toggle() -> void:
	service.toggle_lock(Vector3.ZERO, VIEW_ORIGIN, VIEW)


func _soft(input: Vector3 = Vector3.ZERO) -> TargetPoint:
	return service.find_soft_target(Vector3.ZERO, Vector3.FORWARD, input, VIEW_ORIGIN, VIEW)


func test_points_register_themselves_before_and_after_the_service() -> void:
	var early: TargetPoint = _point(Vector3(0.0, 1.0, -3.0))
	assert_eq(_soft(), early)
	var second := TargetingService.new()
	second.config = config
	add_child_autofree(second)
	assert_eq(second.find_soft_target(Vector3.ZERO, Vector3.FORWARD, Vector3.ZERO, VIEW_ORIGIN, VIEW), early)


func test_unregistered_and_defeated_points_are_ignored() -> void:
	var a: TargetPoint = _point(Vector3(0.0, 1.0, -3.0))
	service.unregister(a)
	assert_null(_soft())
	service.register(a)
	assert_eq(_soft(), a)
	a.defeat()
	assert_null(_soft())
	assert_false(a.is_targetable())


func test_soft_target_follows_the_input() -> void:
	var front: TargetPoint = _point(Vector3(0.0, 1.0, -3.0))
	var right: TargetPoint = _point(Vector3(3.0, 1.0, 0.0))
	assert_eq(_soft(), front)
	assert_eq(_soft(Vector3.RIGHT), right)
	assert_null(_soft(Vector3.LEFT))


func test_targets_behind_a_wall_are_not_chosen() -> void:
	_wall(Vector3(0.0, 2.0, -2.0), Vector3(2.0, 4.0, 0.2))
	var hidden: TargetPoint = _point(Vector3(0.0, 1.0, -3.0))
	var visible_point: TargetPoint = _point(Vector3(4.0, 1.0, -4.0))
	await wait_physics_frames(2)
	assert_eq(_soft(), visible_point)
	_toggle()
	assert_eq(service.locked_target(), visible_point)
	assert_ne(service.locked_target(), hidden)


func test_toggle_locks_and_unlocks() -> void:
	_toggle()
	assert_null(service.locked_target())
	assert_signal_not_emitted(service, "lock_changed")
	var point: TargetPoint = _point(Vector3(0.0, 1.0, -10.0))
	_toggle()
	assert_eq(service.locked_target(), point)
	_toggle()
	assert_null(service.locked_target())
	assert_signal_emit_count(service, "lock_changed", 2)


func test_lock_ignores_targets_outside_the_view() -> void:
	_point(Vector3(0.0, 1.0, 10.0))
	_toggle()
	assert_null(service.locked_target())


func test_lock_breaks_only_beyond_25_m() -> void:
	var point: TargetPoint = _point(Vector3(0.0, 0.0, -20.0))
	_toggle()
	point.position.z = -25.0
	service.tick(Vector3.ZERO, 1.0)
	assert_eq(service.locked_target(), point, "exactly 25 m holds")
	point.position.z = -25.01
	service.tick(Vector3.ZERO, 1.0)
	assert_null(service.locked_target())


func test_lock_breaks_after_90_occluded_frames_at_60_and_120_hz() -> void:
	var point: TargetPoint = _point(Vector3(0.0, 1.0, -10.0))
	var wall: StaticBody3D = _wall(Vector3(0.0, 2.0, -5.0), Vector3(4.0, 4.0, 0.2))
	for frames: float in [1.0, 0.5]:
		wall.collision_layer = 0
		await wait_physics_frames(2)
		_toggle()
		wall.collision_layer = 1 << 4
		await wait_physics_frames(2)
		var ticks: int = int(90.0 / frames)
		for tick: int in ticks - 1:
			service.tick(Vector3.ZERO, frames)
		assert_eq(service.locked_target(), point, "one tick before the limit")
		service.tick(Vector3.ZERO, frames)
		assert_null(service.locked_target(), "at the limit")


func test_occlusion_counter_resets_when_visible() -> void:
	var point: TargetPoint = _point(Vector3(0.0, 1.0, -10.0))
	_toggle()
	var wall: StaticBody3D = _wall(Vector3(0.0, 2.0, -5.0), Vector3(4.0, 4.0, 0.2))
	await wait_physics_frames(2)
	service.tick(Vector3.ZERO, 89.0)
	wall.collision_layer = 0
	await wait_physics_frames(2)
	service.tick(Vector3.ZERO, 1.0)
	wall.collision_layer = 1 << 4
	await wait_physics_frames(2)
	service.tick(Vector3.ZERO, 89.0)
	assert_eq(service.locked_target(), point)
	service.tick(Vector3.ZERO, 1.0)
	assert_null(service.locked_target())


func test_switching_follows_the_screen_order_and_stops_at_the_ends() -> void:
	var middle: TargetPoint = _point(Vector3(0.0, 1.0, -6.0))
	var far_right: TargetPoint = _point(Vector3(6.0, 1.0, -6.0))
	var left: TargetPoint = _point(Vector3(-4.0, 1.0, -8.0))
	# Further away but closer to the centre of the screen than far_right.
	var right: TargetPoint = _point(Vector3(4.0, 1.0, -15.0))
	_toggle()
	assert_eq(service.locked_target(), middle)
	for step: Array in [[1, right], [1, far_right], [1, far_right], [-1, right], [-1, middle], [-1, left], [-1, left]]:
		service.switch_target(step[0] as int, VIEW_ORIGIN, VIEW)
		assert_eq(service.locked_target(), step[1] as TargetPoint)


func test_targets_in_one_line_can_all_be_reached() -> void:
	var points: Array[TargetPoint] = []
	for z: float in [-4.0, -8.0, -12.0]:
		points.append(_point(Vector3(0.0, 1.0, z)))
	_toggle()
	var seen: Dictionary[TargetPoint, bool] = {service.locked_target(): true}
	for side: int in [-1, -1, 1, 1]:
		service.switch_target(side, VIEW_ORIGIN, VIEW)
		seen[service.locked_target()] = true
	assert_eq(seen.size(), points.size())


func test_switching_without_lock_does_nothing() -> void:
	_point(Vector3(0.0, 1.0, -6.0))
	service.switch_target(1, VIEW_ORIGIN, VIEW)
	assert_null(service.locked_target())


func test_kill_moves_to_the_best_remaining_target() -> void:
	var first: TargetPoint = _point(Vector3(0.0, 1.0, -3.0))
	var far: TargetPoint = _point(Vector3(0.0, 1.0, -11.0))
	var near: TargetPoint = _point(Vector3(1.0, 1.0, -5.0))
	_toggle()
	assert_eq(service.locked_target(), first)
	first.defeat()
	assert_eq(service.locked_target(), near)
	near.defeat()
	assert_eq(service.locked_target(), far)
	far.defeat()
	assert_null(service.locked_target())
	assert_signal_emit_count(service, "lock_changed", 4)


func test_kill_ends_the_lock_beyond_60_degrees_or_12_m() -> void:
	# Heights are zero, so that the distances are exact.
	for case: Array in [[59.5, 11.0, true], [60.5, 11.0, false], [-59.5, 11.0, true], [-60.5, 5.0, false],
			[0.0, 12.0, true], [0.0, 12.1, false], [180.0, 3.0, false]]:
		var first: TargetPoint = _point(Vector3(0.0, 0.0, -3.0))
		_toggle()
		service.view_direction = VIEW
		service.tick(Vector3.ZERO, 1.0)
		var next: TargetPoint = _point(Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(case[0] as float)) * (case[1] as float))
		first.defeat()
		assert_eq(service.locked_target() == next, case[2] as bool, str(case))
		assert_eq(service.is_handover(), case[2] as bool, str(case))
		next.defeat()
		assert_null(service.locked_target())


func test_after_a_kill_the_view_counts_and_not_the_fallen_target() -> void:
	var first: TargetPoint = _point(Vector3(0.0, 1.0, -3.0))
	_point(Vector3(-3.0, 1.0, 0.0))
	var right: TargetPoint = _point(Vector3(3.0, 1.0, -1.0))
	_toggle()
	assert_false(service.is_handover(), "chosen by hand")
	service.view_direction = Vector3(1.0, -0.3, -0.5)
	first.defeat()
	assert_eq(service.locked_target(), right)


func test_kill_unlocks_when_retargeting_is_off() -> void:
	config.retarget_on_kill = false
	var first: TargetPoint = _point(Vector3(0.0, 1.0, -3.0))
	_point(Vector3(1.0, 1.0, -5.0))
	_toggle()
	first.defeat()
	assert_null(service.locked_target())


func test_freed_targets_do_not_crash() -> void:
	var parent := Node3D.new()
	add_child(parent)
	var point := TargetPoint.new()
	point.position = Vector3(0.0, 1.0, -3.0)
	parent.add_child(point)
	_toggle()
	assert_eq(service.locked_target(), point)
	parent.free()
	assert_null(service.locked_target())
	service.tick(Vector3.ZERO, 1.0)
	service.switch_target(1, VIEW_ORIGIN, VIEW)
	assert_null(_soft())
	_toggle()
	assert_null(service.locked_target())
