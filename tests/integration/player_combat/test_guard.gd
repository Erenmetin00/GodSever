extends PlayerCombatTestCase


func _contact(enemy: CombatActor, outcome: HitResult.Outcome, hitstop: float = 0.0) -> void:
	apply(hit_event(enemy, player, outcome), hitstop)


## Ticks until Kael leaves the guard state.
func _bound_ticks() -> int:
	for ticks: int in 1000:
		if player.current_state() != Player.STATE_GUARD:
			return ticks
		await step()
	return -1


func test_guard_starts_in_the_tick_of_the_press(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	var before: float = defense.frames
	await press_and_step(InputActions.GUARD)
	assert_eq(player.current_state(), Player.STATE_GUARD)
	assert_eq(defense.calls, ["guard"] as Array[String])
	assert_almost_eq(defense.frames - before, 60.0 / hz, 0.0001, "advanced after begin_guard")
	assert_signal_emit_count(player, "guard_started", 1)


func test_release_costs_16_frames(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	source.press(InputActions.GUARD)
	await step_frames(30.0)
	assert_signal_not_emitted(player, "guard_ended")
	source.release(InputActions.GUARD)
	await step()
	assert_eq(defense.calls[-1], "end_guard", "vulnerable at once")
	assert_signal_emit_count(player, "guard_ended", 1)
	source.press(InputActions.JUMP)
	assert_eq(1 + await _bound_ticks(), roundi(16.0 * hz / 60.0) + 1, "16 frames, then the next tick acts")


func test_a_tap_plays_the_whole_parry_window(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	source.tap(InputActions.GUARD)
	await step_frames(8.0)
	assert_eq(defense.calls, ["guard"] as Array[String])
	await step()
	assert_eq(defense.calls, ["guard", "end_guard"] as Array[String])
	assert_eq(player.current_state(), Player.STATE_GUARD, "recovering")


func test_no_jump_or_attack_while_guarding() -> void:
	await setup_combat()
	await press_and_step(InputActions.GUARD)
	source.move = Vector2(1.0, 0.0)
	for action: StringName in [InputActions.JUMP, InputActions.LIGHT]:
		await press_and_step(action)
		await step(12)
		assert_eq(player.current_state(), Player.STATE_GUARD, action)
	assert_almost_eq(player.global_position, Vector3.ZERO, Vector3.ONE * 0.001, "no guard walk")


func test_guarding_stops_a_run() -> void:
	await setup_combat()
	await start_running()
	await press_and_step(InputActions.GUARD)
	await step(6)
	assert_eq(ground_speed(), 0.0)


func test_everything_is_free_after_a_parry() -> void:
	await setup_combat()
	var enemy: DummyActor = add_enemy(Vector3(0.0, 0.0, -1.5))
	for expected: Array in [
		[InputActions.LIGHT, Player.STATE_ATTACK], [InputActions.DASH, Player.STATE_DASH],
		[InputActions.JUMP, Player.STATE_AIRBORNE],
	] as Array[Array]:
		await press_and_step(InputActions.GUARD)
		await step(3)
		_contact(enemy, HitResult.Outcome.PERFECT_PARRY, 8.0)
		source.press(expected[0])
		await step(8)
		assert_eq(player.current_state(), Player.STATE_GUARD, "hitstop")
		await step()
		assert_eq(player.current_state(), expected[1])
		player.teleport(Transform3D.IDENTITY)
		await step()


func test_release_after_a_parry_is_free() -> void:
	await setup_combat()
	var enemy: DummyActor = add_enemy(Vector3(0.0, 0.0, -1.5))
	source.tap(InputActions.GUARD)
	await step(4)
	_contact(enemy, HitResult.Outcome.PERFECT_PARRY)
	source.move = Vector2(0.0, -1.0)
	await step()
	assert_eq(player.current_state(), Player.STATE_GROUNDED)
	assert_gt(ground_speed(), 0.5)


func test_pressing_again_after_a_parry_starts_a_new_window() -> void:
	await setup_combat()
	var enemy: DummyActor = add_enemy(Vector3(0.0, 0.0, -1.5))
	await press_and_step(InputActions.GUARD)
	await step(3)
	_contact(enemy, HitResult.Outcome.PERFECT_PARRY)
	await press_and_step(InputActions.GUARD)
	assert_eq(defense.calls, ["guard", "end_guard", "guard"] as Array[String])
	assert_signal_emit_count(player, "guard_started", 2)


func test_a_guarded_hit_binds_again() -> void:
	await setup_combat()
	var enemy: DummyActor = add_enemy(Vector3(0.0, 0.0, -1.5))
	await press_and_step(InputActions.GUARD)
	await step(3)
	_contact(enemy, HitResult.Outcome.PERFECT_PARRY)
	await step(6)
	_contact(enemy, HitResult.Outcome.GUARDED)
	await press_and_step(InputActions.LIGHT)
	assert_eq(player.current_state(), Player.STATE_GUARD)


func test_turns_to_the_attacker_on_contact() -> void:
	await setup_combat()
	var enemy: DummyActor = add_enemy(Vector3(1.5, 0.0, 0.0))
	await press_and_step(InputActions.GUARD)
	_contact(enemy, HitResult.Outcome.GUARDED)
	assert_almost_eq(-player.global_basis.z, Vector3.RIGHT, Vector3.ONE * 0.001)


func test_guard_buffered_during_an_attack_and_let_go_still_parries() -> void:
	await setup_combat()
	await press_and_step(InputActions.LIGHT)
	await run_to_frame(13.0)
	source.tap(InputActions.GUARD)
	await step(3)
	assert_eq(action_id(), &"l1")
	await step()
	assert_eq(player.current_state(), Player.STATE_GUARD)
	await step(7)
	assert_eq(defense.calls, ["guard"] as Array[String], "8 full frames")


func test_guard_ends_when_the_ground_is_gone() -> void:
	await setup_combat(60, Vector3.ZERO, false)
	var ground: StaticBody3D = add_box(Vector3(4.0, 1.0, 4.0), Vector3(0.0, -0.5, 0.0))
	player.teleport(Transform3D.IDENTITY)
	await step(2)
	await press_and_step(InputActions.GUARD)
	assert_eq(player.current_state(), Player.STATE_GUARD)
	ground.position.y = -50.0
	await step(2)
	assert_eq(player.current_state(), Player.STATE_AIRBORNE)
	assert_eq(defense.calls[-1], "end_guard")


func test_dash_leaves_a_held_guard_once_the_parry_window_is_over(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	await press_and_step(InputActions.GUARD)
	source.press(InputActions.DASH)
	var guarded: int = 1
	while player.current_state() == Player.STATE_GUARD and guarded < 100:
		await step()
		guarded += 1
	assert_eq(player.current_state(), Player.STATE_DASH, "the early press waited in the buffer")
	assert_eq(guarded - 1, 8 * hz / 60, "all 8 frames of the parry attempt are played")


func test_dash_does_not_shorten_the_recovery_of_a_released_guard() -> void:
	await setup_combat(60)
	await press_and_step(InputActions.GUARD)
	source.release(InputActions.GUARD)
	await step(10)
	await press_and_step(InputActions.DASH)
	assert_eq(player.current_state(), Player.STATE_GUARD)
