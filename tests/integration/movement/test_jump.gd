extends MovementTestCase


## Runs until the player falls. Returns x = height gained, y = seconds to the apex.
func _measure_rise() -> Vector2:
	var from: float = player.global_position.y
	var peak: float = from
	var peak_tick: int = 0
	for tick: int in Engine.physics_ticks_per_second:
		await step()
		if player.global_position.y > peak:
			peak = player.global_position.y
			peak_tick = tick + 1
	return Vector2(peak - from, float(peak_tick) / Engine.physics_ticks_per_second)


func _press_in_next_tick(action: StringName) -> void:
	await step()
	source.press(action)


func test_jump_height_and_apex_time(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	await _press_in_next_tick(InputActions.JUMP)
	var rise: Vector2 = await _measure_rise()
	assert_design(rise.x, 2.4, "jump height m")
	assert_design(rise.y, 0.36, "jump apex s")
	assert_signal_emitted_with_parameters(player, "jumped", [false])
	assert_signal_emit_count(player, "landed", 1)
	assert_eq(player.current_state(), Player.STATE_GROUNDED)


func test_jump_starts_in_the_tick_of_the_press(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	await _press_in_next_tick(InputActions.JUMP)
	await step()
	assert_gt(player.global_position.y, 0.05)
	assert_eq(player.current_state(), Player.STATE_AIRBORNE)


func test_fall_gravity(hz: int = use_parameters(RATES)) -> void:
	await use_rate(hz)
	await spawn(Vector3(0.0, 50.0, 0.0))
	var before: float = player.velocity.y
	await step_frames(12.0)
	assert_design((before - player.velocity.y) / 0.2, 37.0 * 1.25, "fall gravity m/s2")


func test_double_jump_height_and_limit(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	await _press_in_next_tick(InputActions.JUMP)
	await step_frames(25.0)
	await _press_in_next_tick(InputActions.JUMP)
	var from: float = player.global_position.y
	var peak: float = from
	for i: int in roundi(20.0 * CombatClock.ticks_per_frame()) + 1:
		await step()
		peak = maxf(peak, player.global_position.y)
	assert_design(peak - from, 1.8, "double jump height m")
	assert_signal_emitted_with_parameters(player, "jumped", [true])
	await _press_in_next_tick(InputActions.JUMP)
	await step(3)
	assert_signal_emit_count(player, "jumped", 2, "only one double jump")


func test_double_jump_returns_after_landing() -> void:
	await setup_flat(60)
	for i: int in 2:
		await _press_in_next_tick(InputActions.JUMP)
		await step(10)
		await _press_in_next_tick(InputActions.JUMP)
		await step(90)
	assert_signal_emit_count(player, "jumped", 4)
	assert_signal_emit_count(player, "landed", 2)


func test_buffered_jump_fires_on_landing(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	await _press_in_next_tick(InputActions.JUMP)
	await step_frames(4.0)
	await _press_in_next_tick(InputActions.JUMP)
	await step_frames(25.0)
	# With the double jump spent, the press has to wait for the ground.
	while player.global_position.y + player.velocity.y * 5.0 / 60.0 > 0.0:
		await step()
	source.press(InputActions.JUMP)
	assert_signal_emit_count(player, "jumped", 2)
	await step_frames(8.0)
	assert_signal_emit_count(player, "landed", 1)
	assert_signal_emit_count(player, "jumped", 3)
	assert_signal_emitted_with_parameters(player, "jumped", [false])
	assert_gt(player.velocity.y, 0.0)


func _walk_off_ledge(hz: int) -> void:
	await use_rate(hz)
	add_box(Vector3(20.0, 1.0, 20.0), Vector3(0.0, 9.5, 10.0))
	await spawn(Vector3(0.0, 10.0, 2.0))
	source.move = Vector2(0.0, 1.0)
	while player.current_state() == Player.STATE_GROUNDED:
		await step()


func test_ledge_keeps_momentum_and_double_jump(hz: int = use_parameters(RATES)) -> void:
	await _walk_off_ledge(hz)
	assert_almost_eq(player.velocity.z, -6.5, 0.01)
	source.move = Vector2.ZERO
	await step_frames(15.0)
	assert_almost_eq(player.velocity.z, -6.5, 0.01, "momentum stays without input")
	source.press(InputActions.JUMP)
	await step(2)
	assert_signal_emitted_with_parameters(player, "jumped", [true])


func test_coyote_last_valid_frame(hz: int = use_parameters(RATES)) -> void:
	await _walk_off_ledge(hz)
	# One tick is already waited for, so the press lands in the last tick of the sixth frame.
	await step(roundi(6.0 * hz / 60.0) - 1)
	source.press(InputActions.JUMP)
	await step()
	assert_signal_emitted_with_parameters(player, "jumped", [false])


func test_coyote_is_over_one_tick_later(hz: int = use_parameters(RATES)) -> void:
	await _walk_off_ledge(hz)
	await step(roundi(6.0 * hz / 60.0))
	source.press(InputActions.JUMP)
	await step()
	assert_signal_emitted_with_parameters(player, "jumped", [true])


func test_coyote_jump_leaves_the_double_jump() -> void:
	await _walk_off_ledge(60)
	source.press(InputActions.JUMP)
	await step(10)
	source.press(InputActions.JUMP)
	await step(2)
	assert_signal_emit_count(player, "jumped", 2)


func test_ceiling_stops_the_jump() -> void:
	await setup_flat(60)
	add_box(Vector3(10.0, 1.0, 10.0), Vector3(0.0, 3.35, 0.0))
	await _press_in_next_tick(InputActions.JUMP)
	var peak: float = 0.0
	var ticks_up: int = 0
	for i: int in 40:
		await step()
		peak = maxf(peak, player.global_position.y)
		if player.current_state() == Player.STATE_AIRBORNE:
			ticks_up += 1
	assert_between(peak, 0.9, 1.0 + 0.01)
	assert_lt(ticks_up, 22, "falls at once instead of hanging below the ceiling")


func test_no_sticking_to_walls_in_the_air() -> void:
	await setup_flat(60)
	add_box(Vector3(20.0, 20.0, 1.0), Vector3(0.0, 10.0, -1.0))
	await start_running()
	await _press_in_next_tick(InputActions.JUMP)
	var rise: Vector2 = await _measure_rise()
	assert_design(rise.x, 2.4, "jump height against a wall m")
	assert_eq(player.current_state(), Player.STATE_GROUNDED)
