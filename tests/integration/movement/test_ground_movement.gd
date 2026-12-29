extends MovementTestCase


func _distance_per_second(ticks: int) -> float:
	var from: Vector3 = player.global_position
	await step(ticks)
	return from.distance_to(player.global_position) * Engine.physics_ticks_per_second / ticks


func test_run_speed(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	await start_running()
	assert_design(await _distance_per_second(hz), 6.5, "run speed m/s")
	assert_almost_eq(player.global_position.y, 0.0, 0.01)
	assert_signal_not_emitted(player, "state_changed")


func test_full_speed_after_six_frames(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	source.move = Vector2(0.0, 1.0)
	var ticks: int = 0
	while ground_speed() < 6.5 - 0.001 and ticks < hz:
		await step()
		ticks += 1
	assert_design(ticks * 60.0 / hz, 6.0, "acceleration frames")
	source.move = Vector2.ZERO
	await step_frames(7.0)
	assert_almost_eq(ground_speed(), 0.0, 0.001, "stops as fast as it starts")


func test_reacts_in_the_first_tick(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	var from: Vector3 = player.global_position
	await step()
	source.move = Vector2(1.0, 0.0)
	await step()
	assert_gt(player.global_position.x, from.x)


func test_turn_rate(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	await step()
	source.move = Vector2(1.0, 0.0)
	await step_frames(5.0)
	assert_design(rad_to_deg(absf(player.rotation.y)) / 5.0 * 60.0, 720.0, "turn deg/s")
	await step_frames(5.0)
	assert_almost_eq(rad_to_deg(player.rotation.y), -90.0, 0.01, "faces the run direction, without overshoot")


func test_view_yaw_rotates_movement() -> void:
	await setup_flat(60)
	source.view_yaw = PI / 2.0
	await start_running()
	assert_almost_eq(player.velocity.x, -6.5, 0.001)


func test_half_stick_gives_half_speed() -> void:
	await setup_flat(60)
	source.move = Vector2(0.0, 0.5)
	await step(20)
	assert_almost_eq(ground_speed(), 3.25, 0.001)


func test_sprint_starts_after_held_dash_and_ends_on_release(hz: int = use_parameters(RATES)) -> void:
	await setup_flat(hz)
	source.move = Vector2(0.0, 1.0)
	source.dash_held = true
	source.press(InputActions.DASH)
	await step_frames(20.0)
	assert_false(player.is_sprinting(), "not during the dash")
	await step_frames(8.0)
	assert_true(player.is_sprinting())
	assert_design(await _distance_per_second(hz), 8.5, "sprint speed m/s")
	source.dash_held = false
	await step_frames(8.0)
	assert_false(player.is_sprinting())
	assert_almost_eq(ground_speed(), 6.5, 0.001)


func test_sprint_ends_when_stopping_and_needs_a_dash_to_start() -> void:
	await setup_flat(60)
	source.dash_held = true
	await start_running()
	assert_false(player.is_sprinting(), "holding alone is not enough")
	source.press(InputActions.DASH)
	await step(25)
	assert_true(player.is_sprinting())
	source.move = Vector2.ZERO
	await step(2)
	assert_false(player.is_sprinting())
	source.move = Vector2(0.0, 1.0)
	await step(10)
	assert_false(player.is_sprinting())


func test_works_without_visual_and_without_intent_source() -> void:
	await use_rate(60)
	add_floor()
	player = PLAYER_SCENE.instantiate()
	player.get_node("Visual").free()
	add_child_autofree(player)
	await step(10)
	assert_eq(player.current_state(), Player.STATE_GROUNDED)
	source = ScriptedIntentSource.new()
	player.add_child(source)
	player.intent_source = source
	source.move = Vector2(0.0, 1.0)
	source.press(InputActions.JUMP)
	await step(10)
	assert_eq(player.current_state(), Player.STATE_AIRBORNE)
	assert_lt(player.global_position.z, -0.3)


func test_scene_contract() -> void:
	await setup_flat(60)
	var shape: CapsuleShape3D = (player.get_node("Collision") as CollisionShape3D).shape
	assert_almost_eq(shape.height, 1.85, 0.0001)
	assert_almost_eq(shape.radius, 0.35, 0.0001)
	assert_eq(player.collision_layer, 2)
	assert_eq(player.collision_mask, 1)
	assert_not_null(player.get_node_or_null("Visual"))
	var bare: Player = autofree(PLAYER_SCENE.instantiate())
	assert_null(bare.intent_source)
	assert_eq(bare.find_children("*", "IntentSource").size(), 0)


func test_view_yaw_is_the_picture_and_survives_a_teleport() -> void:
	await setup_flat(60)
	source.view_yaw = 0.5
	await step(2)
	assert_eq(player.view_yaw(), 0.5)
	source.screen_yaw = 0.2
	await step(2)
	assert_eq(player.view_yaw(), 0.2)
	player.teleport(Transform3D.IDENTITY)
	assert_eq(player.view_yaw(), 0.2)
