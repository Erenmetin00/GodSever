extends MovementTestCase


## Presses dash and follows it to the end. Returns x = metres, y = frames.
func _measure_dash(direction: Vector2) -> Vector2:
	await step()
	source.move = direction
	source.press(InputActions.DASH)
	var from: Vector3 = player.global_position
	await step()
	var ticks: int = 0
	var last: Vector3 = from
	while player.current_state() == Player.STATE_DASH and ticks < 200:
		last = player.global_position
		ticks += 1
		await step()
	return Vector2(from.distance_to(last), ticks / CombatClock.ticks_per_frame())


func test_ground_dash_from_standstill(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	var dash: Vector2 = await _measure_dash(Vector2(0.0, 1.0))
	assert_design(dash.x, 4.5, "ground dash m")
	assert_almost_eq(dash.x, 4.5, 0.005)
	assert_design(dash.y, 20.0, "ground dash frames")
	assert_signal_emitted_with_parameters(player, "dash_started", [false])
	assert_signal_emit_count(player, "dash_ended", 1)


func test_ground_dash_while_running(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	await start_running()
	assert_almost_eq((await _measure_dash(Vector2(0.0, 1.0))).x, 4.5, 0.005)


func test_ground_dash_against_the_run(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	await start_running()
	var from: Vector3 = player.global_position
	assert_almost_eq((await _measure_dash(Vector2(0.0, -1.0))).x, 4.5, 0.005)
	assert_gt(player.global_position.z, from.z)


func test_dash_without_direction_follows_facing_and_rests(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	source.move = Vector2(1.0, 0.0)
	await step_frames(12.0)
	source.move = Vector2.ZERO
	await step_frames(10.0)
	var from: Vector3 = player.global_position
	assert_almost_eq((await _measure_dash(Vector2.ZERO)).x, 4.5, 0.005)
	await step_frames(20.0)
	assert_almost_eq(player.global_position.x - from.x, 4.5, 0.005, "no slide after the dash")


func test_air_dash(hz: int = use_parameters(RATES)) -> void:
	await use_rate(hz)
	await spawn(Vector3(0.0, 80.0, 0.0))
	var dash: Vector2 = await _measure_dash(Vector2(0.0, 1.0))
	assert_design(dash.x, 4.0, "air dash m")
	assert_almost_eq(dash.x, 4.0, 0.005)
	assert_design(dash.y, 18.0, "air dash frames")
	assert_signal_emitted_with_parameters(player, "dash_started", [true])


func test_one_air_dash_per_airtime() -> void:
	await setup_flat(60)
	for airtime: int in 2:
		source.press(InputActions.JUMP)
		await step(12)
		source.press(InputActions.DASH)
		await step(19)
		source.press(InputActions.DASH)
		await step(2)
		assert_signal_emit_count(player, "dash_started", airtime + 1)
		await step(60)
		assert_eq(player.current_state(), Player.STATE_GROUNDED)


func test_air_dash_suspends_gravity_and_leaves_the_double_jump() -> void:
	await use_rate(60)
	await spawn(Vector3(0.0, 80.0, 0.0))
	source.press(InputActions.DASH)
	await step(2)
	var height: float = player.global_position.y
	await step(15)
	assert_almost_eq(player.global_position.y, height, 0.0001)
	source.press(InputActions.JUMP)
	await step(2)
	assert_signal_emitted_with_parameters(player, "jumped", [true])


func test_buffered_dash_chains_without_a_gap() -> void:
	await setup_flat(60)
	await step()
	source.move = Vector2(0.0, 1.0)
	source.press(InputActions.DASH)
	await step(16)
	assert_eq(player.dash_frame(), 16)
	source.press(InputActions.DASH)
	await step(4)
	assert_eq(player.dash_frame(), 20)
	assert_almost_eq(player.global_position.z, -4.5, 0.005)
	await step()
	assert_eq(player.dash_frame(), 1)
	await step(19)
	assert_eq(player.dash_frame(), 20)
	assert_almost_eq(player.global_position.z, -9.0, 0.01)
	assert_signal_emit_count(player, "dash_started", 2)


func test_dash_frame_counts_authored_frames(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	assert_eq(player.dash_frame(), 0)
	await step()
	source.press(InputActions.DASH)
	var per_frame: int = roundi(hz / 60.0)
	for tick: int in 20 * per_frame:
		await step()
		assert_eq(player.dash_frame(), floori(float(tick) / per_frame) + 1)
	await step()
	assert_eq(player.dash_frame(), 0)


func test_jump_leaves_the_dash_from_frame_ten(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	await step()
	source.move = Vector2(0.0, 1.0)
	source.press(InputActions.DASH)
	# Eight frames have passed; the press is offered in every tick of frame 9 and has to wait.
	await step_frames(8.0)
	source.press(InputActions.JUMP)
	await step_frames(1.0)
	assert_eq(player.dash_frame(), 9)
	assert_eq(player.current_state(), Player.STATE_DASH)
	await step()
	assert_eq(player.current_state(), Player.STATE_AIRBORNE, "in place of frame 10")
	assert_signal_emitted_with_parameters(player, "jumped", [false])
	assert_signal_emit_count(player, "dash_ended", 1)
	assert_lt(ground_speed(), 6.6, "launch speed of the dash is not carried over")


func test_dash_has_priority_when_both_are_legal() -> void:
	await setup_flat(60)
	source.press(InputActions.JUMP)
	source.press(InputActions.DASH)
	await step(2)
	assert_eq(player.current_state(), Player.STATE_DASH)


func test_dash_into_a_wall_stops_without_tunnelling(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	add_box(Vector3(20.0, 6.0, 0.05), Vector3(0.0, 3.0, -2.0))
	await _measure_dash(Vector2(0.0, 1.0))
	assert_almost_eq(player.global_position.z, -2.0 + 0.025 + 0.35, 0.01)
	assert_almost_eq(player.global_position.y, 0.0, 0.01)


func test_dash_along_a_wall_slides() -> void:
	await setup_flat(60)
	add_box(Vector3(40.0, 6.0, 1.0), Vector3(0.0, 3.0, -1.5))
	await _measure_dash(Vector2(1.0, 1.0).normalized())
	assert_gt(player.global_position.x, 2.5)
	assert_gt(player.global_position.z, -0.66)


func test_ground_dash_over_a_ledge_keeps_height_and_distance(hz: int = use_parameters(RATES)) -> void:
	await use_rate(hz)
	add_box(Vector3(20.0, 1.0, 20.0), Vector3(0.0, 9.5, 10.0))
	await spawn(Vector3(0.0, 10.0, 1.0))
	var dash: Vector2 = await _measure_dash(Vector2(0.0, 1.0))
	assert_almost_eq(dash.x, 4.5, 0.01)
	assert_eq(player.current_state(), Player.STATE_AIRBORNE)
	source.press(InputActions.DASH)
	await step()
	assert_signal_emitted_with_parameters(player, "dash_started", [true])


func test_hitstop_during_a_dash_keeps_its_length() -> void:
	await setup_flat(60)
	await step()
	source.move = Vector2(0.0, 1.0)
	source.press(InputActions.DASH)
	await step(8)
	player.clock.add_hitstop(5.0)
	await step(5)
	assert_eq(player.dash_frame(), 8)
	await step(12)
	assert_eq(player.dash_frame(), 20)
	assert_almost_eq(player.global_position.z, -4.5, 0.005)
