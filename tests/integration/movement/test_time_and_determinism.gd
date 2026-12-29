extends MovementTestCase


func test_half_speed_clock_slows_everything(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	await start_running()
	player.clock.set_slow(&"test", 0.5)
	await step()
	var from: Vector3 = player.global_position
	await step(hz)
	assert_design(from.distance_to(player.global_position), 3.25, "metres in 1 s at half speed")
	assert_almost_eq(ground_speed(), 6.5, 0.001, "stored speed stays in local time")


func test_slow_jump_and_dash_keep_their_shape(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	player.clock.set_slow(&"test", 0.5)
	await step()
	source.press(InputActions.JUMP)
	var peak: float = 0.0
	var peak_tick: int = 0
	for tick: int in hz * 2:
		await step()
		if player.global_position.y > peak:
			peak = player.global_position.y
			peak_tick = tick + 1
	assert_design(peak, 2.4, "slow jump height m")
	assert_design(float(peak_tick) / hz, 0.72, "slow jump apex s")
	var from: Vector3 = player.global_position
	source.press(InputActions.DASH)
	await step_frames(40.0)
	assert_eq(player.dash_frame(), 20)
	assert_almost_eq(from.distance_to(player.global_position), 4.5, 0.005)


func test_hitstop_freezes_and_restores(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	source.move = Vector2(1.0, 0.0)
	source.press(InputActions.JUMP)
	await step_frames(10.0)
	player.clock.add_hitstop(6.0)
	var position: Vector3 = player.global_position
	var velocity: Vector3 = player.velocity
	await step_frames(6.0)
	assert_eq(player.global_position, position)
	assert_eq(player.velocity, velocity)
	await step()
	assert_ne(player.global_position, position)
	assert_almost_eq(player.velocity.x, velocity.x, 1.2)
	assert_almost_eq(player.velocity.y, velocity.y - 37.0 / hz, 0.01)


func test_press_before_hitstop_survives_it() -> void:
	await setup_flat(60)
	await step()
	player.clock.add_hitstop(20.0)
	source.press(InputActions.JUMP)
	await step(20)
	assert_eq(player.current_state(), Player.STATE_GROUNDED)
	await step()
	assert_eq(player.current_state(), Player.STATE_AIRBORNE)


func _run_script() -> PackedVector3Array:
	var path := PackedVector3Array()
	await spawn()
	for tick: int in 240:
		await step()
		path.append(player.global_position)
		source.move = Vector2.from_angle(tick / 40.0)
		source.dash_held = tick % 90 > 30
		if tick % 37 == 5:
			source.press(InputActions.JUMP)
		if tick % 53 == 20:
			source.press(InputActions.DASH)
	# Not freed here: GUT's signal watcher hangs now and then when a watched object is gone before the test ends.
	player.process_mode = Node.PROCESS_MODE_DISABLED
	return path


func test_same_inputs_give_the_same_path(hz: int = use_parameters(RATES)) -> void:
	await use_rate(hz)
	add_floor()
	add_box(Vector3(4.0, 0.3, 4.0), Vector3(3.0, 0.15, 3.0))
	add_box(Vector3(1.0, 4.0, 6.0), Vector3(-3.0, 2.0, 0.0), Vector3(0.0, 30.0, 0.0))
	var first: PackedVector3Array = await _run_script()
	var second: PackedVector3Array = await _run_script()
	assert_eq(first, second)
	assert_gt(first[0].distance_to(first[-1]), 0.5)


func test_teleport_clears_motion(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	source.move = Vector2(0.0, 1.0)
	source.press(InputActions.DASH)
	await step_frames(5.0)
	source.move = Vector2.ZERO
	player.teleport(Transform3D(Basis(Vector3.UP, 1.0), Vector3(20.0, 0.0, 5.0)))
	assert_eq(player.velocity, Vector3.ZERO)
	assert_eq(player.dash_frame(), 0)
	assert_signal_emit_count(player, "dash_ended", 1)
	await step(5)
	assert_almost_eq(player.global_position, Vector3(20.0, 0.0, 5.0), Vector3.ONE * 0.01)
	assert_almost_eq(player.rotation.y, 1.0, 0.001)
	assert_signal_not_emitted(player, "landed")
	source.press(InputActions.JUMP)
	await step(2)
	assert_signal_emitted_with_parameters(player, "jumped", [false])


func test_teleport_into_the_air_has_no_coyote_jump() -> void:
	await setup_flat(60)
	player.teleport(Transform3D(Basis.IDENTITY, Vector3(0.0, 30.0, 0.0)))
	source.press(InputActions.JUMP)
	await step(2)
	assert_signal_emitted_with_parameters(player, "jumped", [true])


func test_teleport_does_not_smear_the_interpolated_position() -> void:
	await setup_flat(60)
	await start_running()
	player.teleport(Transform3D(Basis.IDENTITY, Vector3(50.0, 0.0, 0.0)))
	assert_almost_eq(player.get_global_transform_interpolated().origin.x, 50.0, 0.01)
