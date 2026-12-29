extends GutTest
## Soft targeting as the player input uses it: one question per physics tick, with a memory.

const VIEW_ORIGIN := Vector3(0.0, 1.5, 4.0)
const VIEW := Vector3.FORWARD

var config: CameraConfig
var service: TargetingService


func before_each() -> void:
	config = (load("res://data/camera/camera_config.tres") as CameraConfig).duplicate()
	service = TargetingService.new()
	service.config = config
	add_child_autofree(service)


func _point(degrees: float, distance: float, height: float = 0.0) -> TargetPoint:
	var point := TargetPoint.new()
	point.position = _at(degrees, distance) + Vector3.UP * height
	add_child_autofree(point)
	return point


## Positive angles are to the right.
func _at(degrees: float, distance: float = 1.0) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(-degrees)) * distance


func _aim(move: Vector3 = Vector3.ZERO, facing: Vector3 = Vector3.FORWARD) -> Vector3:
	return service.aim_direction(Vector3.ZERO, facing, move, VIEW_ORIGIN, VIEW)


func test_flat_vector_to_the_target_or_zero() -> void:
	assert_eq(_aim(), Vector3.ZERO, "nobody there")
	_point(30.0, 3.0, 1.2)
	assert_almost_eq(_aim(), _at(30.0, 3.0), Vector3.ONE * 0.001)
	assert_eq(_aim(_at(180.0)), Vector3.ZERO, "stick away from everyone")


func test_only_within_6_m_and_60_degrees() -> void:
	var point: TargetPoint = _point(0.0, 6.0)
	assert_ne(_aim(), Vector3.ZERO)
	point.position = _at(0.0, 6.1)
	assert_eq(_aim(), Vector3.ZERO)
	point.position = _at(61.0, 3.0)
	assert_eq(_aim(), Vector3.ZERO)
	assert_ne(_aim(_at(61.0)), Vector3.ZERO, "the stick replaces the facing")


func test_works_through_player_input() -> void:
	_point(30.0, 3.0)
	var input := PlayerInput.new()
	add_child_autofree(input)
	input.aim_direction_provider = func(move: Vector3) -> Vector3: return _aim(move)
	assert_almost_eq(input.sample().aim_direction, _at(30.0), Vector3.ONE * 0.001)


func test_two_similar_targets_never_flicker() -> void:
	var left: TargetPoint = _point(-20.0, 3.0)
	var right: TargetPoint = _point(20.0, 3.0)
	var last: float = signf(_aim().x)
	var changes: int = 0
	# Both sway, so that the better one alternates all the time.
	for tick: int in 240:
		var sway: float = sin(tick * 0.4) * 3.0
		left.position = _at(-20.0 + sway, 3.0 - sway * 0.05)
		right.position = _at(20.0 + sway, 3.0 + sway * 0.05)
		var move: Vector3 = _at(sin(tick * 0.7) * 5.0) if tick > 120 else Vector3.ZERO
		var side: float = signf(_aim(move).x)
		changes += int(side != last)
		last = side
	assert_eq(changes, 0)


func test_without_memory_the_same_scene_would_flicker() -> void:
	# Guards the test above: the scene must really be a hard one.
	config.soft_keep_margin = 0.0
	var left: TargetPoint = _point(-20.0, 3.0)
	var right: TargetPoint = _point(20.0, 3.0)
	var sides: Dictionary[float, bool] = {}
	for tick: int in 60:
		var sway: float = sin(tick * 0.4) * 3.0
		left.position = _at(-20.0 + sway, 3.0 - sway * 0.05)
		right.position = _at(20.0 + sway, 3.0 + sway * 0.05)
		sides[signf(_aim().x)] = true
	assert_eq(sides.size(), 2)


func test_clearly_better_target_wins_in_the_end() -> void:
	var near: TargetPoint = _point(-20.0, 2.0)
	var other: TargetPoint = _point(20.0, 5.0)
	assert_lt(_aim().x, 0.0)
	near.position = _at(-55.0, 5.5)
	other.position = _at(0.0, 2.0)
	assert_almost_eq(_aim(), _at(0.0, 2.0), Vector3.ONE * 0.001)


func test_stick_towards_another_enemy_wins_at_once() -> void:
	# Worst case for the stick: the first target is near and in the middle, the other one far away at the side.
	_point(0.0, 1.0)
	_point(50.0, 5.8)
	assert_almost_eq(_aim(), _at(0.0, 1.0), Vector3.ONE * 0.001)
	assert_almost_eq(_aim(_at(50.0)), _at(50.0, 5.8), Vector3.ONE * 0.001)
	assert_almost_eq(_aim(_at(50.0) * 0.3), _at(50.0, 5.8), Vector3.ONE * 0.001, "strength does not matter")
	assert_almost_eq(_aim(_at(0.0)), _at(0.0, 1.0), Vector3.ONE * 0.001, "and back")


func test_a_stick_on_the_border_between_two_targets_does_not_flicker() -> void:
	_point(-15.0, 3.0)
	_point(15.0, 3.0)
	var changes: int = 0
	var last: float = signf(_aim(_at(-15.0)).x)
	for tick: int in 120:
		var side: float = signf(_aim(_at(sin(tick * 0.9) * 4.0)).x)
		changes += int(side != last)
		last = side
	assert_eq(changes, 0)


func test_dead_and_untargetable_points_never_count() -> void:
	var near: TargetPoint = _point(0.0, 2.0)
	var other: TargetPoint = _point(30.0, 4.0)
	assert_almost_eq(_aim(), _at(0.0, 2.0), Vector3.ONE * 0.001)
	near.queue_free()
	assert_false(near.is_targetable(), "precondition: not defeated, but no target any more")
	assert_almost_eq(_aim(_at(0.0)), _at(30.0, 4.0), Vector3.ONE * 0.001, "even with the stick towards it")
	other.defeat()
	assert_eq(_aim(), Vector3.ZERO)
	await wait_physics_frames(2)
	assert_eq(_aim(), Vector3.ZERO, "freed")


func test_a_wall_hides_the_target() -> void:
	_point(0.0, 3.0, 1.2)
	assert_ne(_aim(), Vector3.ZERO)
	var wall := StaticBody3D.new()
	wall.collision_layer = 1 << 4
	wall.position = Vector3(0.0, 2.0, -2.0)
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 4.0, 0.2)
	collision.shape = box
	wall.add_child(collision)
	add_child_autofree(wall)
	await wait_physics_frames(2)
	assert_eq(_aim(), Vector3.ZERO)
	assert_eq(_aim(Vector3.FORWARD), Vector3.ZERO)


func test_a_lock_has_priority_and_is_remembered() -> void:
	_point(-20.0, 3.0)
	_point(20.0, 3.0)
	service.toggle_lock(Vector3.ZERO, VIEW_ORIGIN, _at(20.0))
	var locked: TargetPoint = service.locked_target()
	assert_eq(_aim(), Vector3.ZERO)
	service.toggle_lock(Vector3.ZERO, VIEW_ORIGIN, VIEW)
	assert_almost_eq(_aim(), Vector3(locked.position.x, 0.0, locked.position.z), Vector3.ONE * 0.001)


func test_target_straight_above_gives_no_direction() -> void:
	_point(0.0, 0.0, 3.0)
	assert_eq(_aim(), Vector3.ZERO)


func test_no_config_no_direction() -> void:
	_point(0.0, 3.0)
	service.config = null
	assert_eq(_aim(Vector3.FORWARD), Vector3.ZERO)
