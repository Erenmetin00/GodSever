extends PlayerCombatTestCase


func _give_motion(slot: StringName, keys: PackedVector2Array) -> void:
	weapon.slot(slot).motion_keys = keys


func test_motion_covers_its_keys_and_rests_in_hitstop(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	_give_motion(&"l1", [Vector2(0, 0), Vector2(8, 0.2), Vector2(14, 1.2)])
	await press_and_step(InputActions.LIGHT)
	await run_to_frame(10.0)
	player.clock.add_hitstop(6.0)
	var frozen: Vector3 = player.global_position
	await step_frames(6.0)
	assert_eq(player.global_position, frozen)
	await run_to_frame(38.0)
	assert_almost_eq(player.global_position, Vector3(0.0, 0.0, -1.2), Vector3.ONE * 0.005)


func test_a_run_ends_within_a_few_frames(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	await start_running()
	var from: float = player.global_position.z
	await press_and_step(InputActions.LIGHT)
	await step_frames(4.0)
	assert_eq(ground_speed(), 0.0)
	var slid: float = from - player.global_position.z
	assert_between(slid, 0.15, 0.25)
	await run_to_frame(38.0)
	assert_almost_eq(from - player.global_position.z, slid, 0.001, "the stick does not move him")


func test_control_returns_after_total() -> void:
	await setup_combat()
	await press_and_step(InputActions.LIGHT)
	source.move = Vector2(0.0, 1.0)
	await run_to_frame(38.0)
	assert_eq(ground_speed(), 0.0)
	await step()
	assert_gt(ground_speed(), 1.0, "the tick after the last frame")


func test_motion_stops_at_a_ledge(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz, Vector3.ZERO, false)
	add_box(Vector3(10.0, 1.0, 10.0), Vector3(0.0, -0.5, 4.0))
	player.teleport(Transform3D.IDENTITY)
	await step(3)
	_give_motion(&"l1", [Vector2(0, 0), Vector2(14, 3.0)])
	await press_and_step(InputActions.LIGHT)
	await run_to_frame(38.0)
	assert_true(player.motor.grounded)
	assert_between(player.global_position.z, -0.95, -0.85, "ledge at -1.0")


func test_motion_follows_a_step_down() -> void:
	await setup_combat(60, Vector3.ZERO, false)
	add_box(Vector3(10.0, 1.0, 4.0), Vector3(0.0, -0.5, 1.0))
	add_box(Vector3(10.0, 1.0, 4.0), Vector3(0.0, -0.75, -3.0))
	player.teleport(Transform3D.IDENTITY)
	await step(3)
	_give_motion(&"l1", [Vector2(0, 0), Vector2(14, 3.0)])
	await press_and_step(InputActions.LIGHT)
	await run_to_frame(38.0)
	assert_almost_eq(player.global_position.y, -0.25, 0.01, "a step is no ledge")
	# Rolling over the edge costs a few centimetres, as it does when running.
	assert_between(player.global_position.z, -3.01, -2.9)


func test_motion_ends_in_front_of_an_enemy(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	_give_motion(&"l1", [Vector2(0, 0), Vector2(14, 3.0)])
	var enemy: DummyActor = add_enemy(Vector3(0.0, 0.0, -2.0))
	var bystander: DummyActor = add_enemy(Vector3(1.2, 0.0, -0.8))
	await press_and_step(InputActions.LIGHT)
	await run_to_frame(38.0)
	var gap: float = 0.7 + player.combat_config.enemy_gap_m
	assert_almost_eq(player.global_position.z, -2.0 + gap, 0.01)
	assert_almost_eq(enemy.global_position.z, -2.0, 0.001, "not pushed")
	assert_almost_eq(bystander.global_position.x, 1.2, 0.001)


func _yaw_after(frame: float) -> float:
	await run_to_frame(frame)
	return rad_to_deg(player.rotation.y)


func test_turns_to_the_lock_up_to_the_limit_in_startup_only(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	source.lock_direction = Vector3.LEFT
	source.move = Vector2(1.0, 0.0)
	await press_and_step(InputActions.LIGHT)
	assert_almost_eq(await _yaw_after(12.0), 60.0, 0.01, "lock before stick, 60 of 90 degrees")
	source.lock_direction = Vector3.FORWARD
	assert_almost_eq(await _yaw_after(38.0), 60.0, 0.01)


func test_turns_to_the_stick_without_a_lock() -> void:
	await setup_combat()
	source.move = Vector2(-1.0, 1.0).normalized()
	await press_and_step(InputActions.LIGHT)
	assert_almost_eq(await _yaw_after(12.0), 45.0, 0.01)


func test_soft_target_comes_after_the_lock_and_before_the_stick(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	source.aim_direction = Vector3(-1.0, 0.0, -1.0).normalized()
	source.move = Vector2(1.0, 0.0)
	await press_and_step(InputActions.LIGHT)
	assert_almost_eq(await _yaw_after(12.0), 45.0, 0.01, "not to the stick on the right")
	player.teleport(Transform3D.IDENTITY)
	source.aim_direction = Vector3(-0.1, 0.0, 1.0).normalized()
	await press_and_step(InputActions.HEAVY, BACK)
	assert_almost_eq(await _yaw_after(15.0), 60.0, 0.01, "up to the limit, also with Back")
	player.teleport(Transform3D.IDENTITY)
	source.lock_direction = Vector3(1.0, 0.0, -1.0).normalized()
	await press_and_step(InputActions.LIGHT)
	assert_almost_eq(await _yaw_after(12.0), -45.0, 0.01)


func test_back_keeps_the_facing_unless_locked() -> void:
	await setup_combat()
	source.move = Vector2(0.2, -1.0).normalized()
	await press_and_step(InputActions.HEAVY, BACK)
	assert_eq(action_id(), &"bh")
	assert_almost_eq(await _yaw_after(15.0), 0.0, 0.01)
	player.teleport(Transform3D.IDENTITY)
	source.move = Vector2.ZERO
	await step()
	source.move = Vector2(0.0, -1.0)
	source.lock_direction = Vector3(-1.0, 0.0, -1.0).normalized()
	await press_and_step(InputActions.HEAVY, BACK)
	assert_almost_eq(await _yaw_after(15.0), 45.0, 0.01)
