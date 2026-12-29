extends MovementTestCase


## A slope rising towards -Z that starts at z = 0, with flat ground before it.
func _add_slope(degrees: float) -> void:
	var angle: float = deg_to_rad(degrees)
	var along := Vector3(0.0, sin(angle), -cos(angle))
	var normal := Vector3(0.0, cos(angle), sin(angle))
	add_box(Vector3(20.0, 2.0, 40.0), along * 20.0 - normal, Vector3(degrees, 0.0, 0.0))


## Steps rising towards -Z, the first riser at z = -2.
func _add_stairs(height: float, depth: float, count: int) -> void:
	for i: int in count:
		var top: float = height * (i + 1)
		add_box(Vector3(10.0, top, depth), Vector3(0.0, top * 0.5, -2.0 - depth * (i + 0.5)))


func test_slope_up_and_down_at_constant_speed(p: Array = use_parameters(
		[[60, 20.0], [120, 20.0], [60, 45.0], [120, 45.0]])) -> void:
	var hz: int = p[0]
	var degrees: float = p[1]
	await setup_flat(hz)
	_add_slope(degrees)
	await start_running()
	await step_frames(30.0)
	for direction: float in [1.0, -1.0]:
		source.move = Vector2(0.0, direction)
		await step_frames(15.0)
		var from: Vector3 = player.global_position
		await step_frames(20.0)
		assert_design(from.distance_to(player.global_position) * 3.0, 6.5, "speed on %d deg, %+d" % [degrees, direction])
	assert_signal_not_emitted(player, "state_changed", "never leaves the ground")


func test_downhill_dash_stays_on_the_ground(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	_add_slope(45.0)
	await start_running()
	await step_frames(80.0)
	source.move = Vector2.ZERO
	await step_frames(10.0)
	source.move = Vector2(0.0, -1.0)
	source.press(InputActions.DASH)
	await step_frames(30.0)
	assert_signal_not_emitted(player, "landed")
	assert_eq(player.current_state(), Player.STATE_GROUNDED)


func test_standing_on_a_slope_does_not_slide() -> void:
	await setup_flat(60)
	_add_slope(45.0)
	await start_running()
	await step(30)
	source.move = Vector2.ZERO
	await step(10)
	var from: Vector3 = player.global_position
	await step(60)
	assert_almost_eq(from.distance_to(player.global_position), 0.0, 0.001)


func test_too_steep_slope_is_not_climbed() -> void:
	await setup_flat(60)
	_add_slope(55.0)
	await start_running()
	await step(60)
	assert_lt(player.global_position.y, 0.35)


func test_stairs_up_and_down_without_losing_speed(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	_add_stairs(0.3, 1.0, 5)
	add_box(Vector3(10.0, 1.5, 20.0), Vector3(0.0, 0.75, -17.0))
	await start_running()
	var from: float = player.global_position.z
	var highest_rise: float = 0.0
	var before: float = player.global_position.y
	for i: int in hz:
		await step()
		highest_rise = maxf(highest_rise, player.global_position.y - before)
		before = player.global_position.y
	assert_almost_eq(player.global_position.y, 1.5, 0.01)
	assert_design(from - player.global_position.z, 6.5, "horizontal speed over 0.3 m steps")
	assert_lt(highest_rise, 0.25, "the climb is spread over several ticks")
	source.move = Vector2(0.0, -1.0)
	await step_frames(100.0)
	assert_almost_eq(player.global_position.y, 0.0, 0.01)
	assert_signal_not_emitted(player, "state_changed", "never airborne on stairs")


func test_narrow_stairs_and_dash_over_steps(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	_add_stairs(0.3, 0.4, 6)
	add_box(Vector3(10.0, 1.8, 20.0), Vector3(0.0, 0.9, -14.4))
	await step()
	source.move = Vector2(0.0, 1.0)
	source.press(InputActions.DASH)
	await step_frames(20.0)
	assert_almost_eq(player.global_position.z, -4.5, 0.05)
	await step_frames(20.0)
	assert_almost_eq(player.global_position.y, 1.8, 0.01)
	assert_signal_not_emitted(player, "landed")


func test_higher_step_blocks() -> void:
	await setup_flat(60)
	add_box(Vector3(10.0, 0.4, 5.0), Vector3(0.0, 0.2, -4.0))
	await start_running()
	await step(60)
	assert_almost_eq(player.global_position.y, 0.0, 0.01)
	assert_almost_eq(player.global_position.z, -1.15, 0.02)


func test_step_under_a_low_ceiling_blocks() -> void:
	await setup_flat(60)
	add_box(Vector3(10.0, 0.3, 5.0), Vector3(0.0, 0.15, -4.0))
	add_box(Vector3(10.0, 1.0, 5.0), Vector3(0.0, 2.5, -4.0))
	await start_running()
	await step(60)
	assert_gt(player.global_position.z, -1.5)
	assert_lt(player.global_position.y, 0.2)


func test_wall_stops_and_lets_go() -> void:
	await setup_flat(60)
	add_box(Vector3(40.0, 6.0, 1.0), Vector3(0.0, 3.0, -2.0))
	await start_running()
	await step(30)
	assert_almost_eq(ground_speed(), 0.0, 0.01, "no hidden speed into the wall")
	source.move = Vector2(1.0, 1.0).normalized()
	await step(20)
	assert_almost_eq(player.velocity.x, 6.5 * sqrt(0.5), 0.05, "slides along")
	var from: float = player.global_position.z
	source.move = Vector2(0.0, -1.0)
	await step(3)
	assert_gt(player.global_position.z, from + 0.02)


func test_sprint_off_a_ledge_keeps_sprint_speed() -> void:
	await use_rate(60)
	add_box(Vector3(20.0, 1.0, 20.0), Vector3(0.0, 9.5, 10.0))
	await spawn(Vector3(0.0, 10.0, 8.0))
	source.move = Vector2(0.0, 1.0)
	source.dash_held = true
	source.press(InputActions.DASH)
	while player.current_state() != Player.STATE_AIRBORNE:
		await step()
	await step(15)
	assert_almost_eq(player.velocity.z, -8.5, 0.01)
