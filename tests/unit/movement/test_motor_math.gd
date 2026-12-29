extends GutTest
## Pure integration and dash curve, without a physics world.

const CONFIG: MovementConfig = preload("res://data/player/movement_config.tres")
const TOLERANCE := 0.02


## Returns x = highest sampled height, y = seconds until the vertical speed is no longer positive.
func _rise(speed: float, hz: float) -> Vector2:
	var height: float = 0.0
	var peak: float = 0.0
	var ticks: int = 0
	var current: float = speed
	while current > 0.0:
		var result: Vector2 = Motor.integrate_vertical(current, 1.0 / hz, CONFIG)
		height += result.x
		current = result.y
		peak = maxf(peak, height)
		ticks += 1
	return Vector2(peak, ticks / hz)


func test_jump_height_matches_design(hz: float = use_parameters([60.0, 120.0])) -> void:
	assert_between(_rise(CONFIG.jump_speed, hz).x, 2.4 * (1.0 - TOLERANCE), 2.4 * (1.0 + TOLERANCE))


func test_double_jump_height_matches_design(hz: float = use_parameters([60.0, 120.0])) -> void:
	var speed: float = Motor.speed_for_height(CONFIG.double_jump_height_m, CONFIG.rise_gravity)
	assert_between(_rise(speed, hz).x, 1.8 * (1.0 - TOLERANCE), 1.8 * (1.0 + TOLERANCE))


func test_result_does_not_depend_on_step_size_across_the_apex() -> void:
	var whole: Vector2 = Motor.integrate_vertical(1.0, 0.1, CONFIG)
	var height: float = 0.0
	var speed: float = 1.0
	for i: int in 10:
		var part: Vector2 = Motor.integrate_vertical(speed, 0.01, CONFIG)
		height += part.x
		speed = part.y
	assert_almost_eq(whole.x, height, 0.0001)
	assert_almost_eq(whole.y, speed, 0.0001)


func test_fall_uses_the_multiplier_and_stops_at_the_limit() -> void:
	var fall: Vector2 = Motor.integrate_vertical(0.0, 0.1, CONFIG)
	assert_almost_eq(fall.y, -37.0 * 1.25 * 0.1, 0.0001)
	assert_almost_eq(fall.x, -0.5 * 37.0 * 1.25 * 0.01, 0.0001)
	var long_fall: Vector2 = Motor.integrate_vertical(0.0, 10.0, CONFIG)
	assert_almost_eq(long_fall.y, -CONFIG.max_fall_speed, 0.0001)
	assert_almost_eq(Motor.integrate_vertical(-CONFIG.max_fall_speed, 1.0, CONFIG).x, -CONFIG.max_fall_speed, 0.0001)


func test_dash_steps_sum_to_the_distance_for_any_step() -> void:
	for step: float in [1.0, 0.5, 0.75, 0.37]:
		var sum: float = 0.0
		var elapsed: float = 0.0
		while elapsed < 20.0:
			var next: float = minf(elapsed + step, 20.0)
			sum += DashState.distance_at(next, 20.0, 4.5, 6.5) - DashState.distance_at(elapsed, 20.0, 4.5, 6.5)
			elapsed = next
		assert_almost_eq(sum, 4.5, 0.0001, "step %f" % step)


func test_dash_starts_fast_and_never_speeds_up() -> void:
	var previous: float = INF
	for frame: int in range(1, 21):
		var travelled: float = DashState.distance_at(frame, 20.0, 4.5, 6.5) - DashState.distance_at(frame - 1, 20.0, 4.5, 6.5)
		assert_lt(travelled, previous)
		previous = travelled
	assert_gt(DashState.distance_at(10.0, 20.0, 4.5, 6.5), 4.5 * 0.6)
