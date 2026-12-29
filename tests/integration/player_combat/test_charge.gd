extends PlayerCombatTestCase
## Charge, GS-HC and Carried Charge (plan, I-20 and I-23).


## Presses Heavy and lets `frames` authored frames be played with it held.
func _hold(frames: float) -> void:
	source.press(InputActions.HEAVY)
	await step_frames(frames)


func _release_and_step() -> void:
	source.release(InputActions.HEAVY)
	await step()


func _charge_mult() -> float:
	var request := HitRequest.new()
	player.fill_request(request)
	return request.charge_mult


func test_heavy_starts_at_once_and_a_tap_stays_the_neutral_heavy(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	await press_and_step(InputActions.HEAVY)
	assert_eq(action_id(), &"h")
	assert_eq(player.runner.frame(), 1)
	await run_to_frame(20.0)
	await _release_and_step()
	assert_eq(action_id(), &"h", "let go after frame 20 was played")
	assert_eq(player.runner.frame(), 21)
	assert_signal_not_emitted(player, "charge_started")


func test_level_and_first_frame_after_the_release(p: Array = use_parameters([
	[60, 21, 1.0], [60, 44, 1.0], [60, 45, 1.6], [60, 59, 1.6], [120, 21, 1.0], [120, 44, 1.0], [120, 45, 1.6],
])) -> void:
	await setup_combat(p[0])
	await _hold(p[1])
	assert_eq(player.current_state(), Player.STATE_CHARGE)
	assert_eq(action_id(), &"")
	assert_almost_eq(player.charge_progress(), p[1] / 60.0, 0.001)
	await _release_and_step()
	assert_eq(action_id(), &"hc")
	assert_eq(player.runner.frame(), 21)
	assert_almost_eq(_charge_mult(), p[2], 0.0001)
	assert_signal_emitted_with_parameters(player, "charge_ended", [true])
	assert_eq(player.charge_level(), 0)
	assert_eq(get_signal_emit_count(player, "charge_level_reached"), 1 if p[2] == 1.0 else 2)


func test_releases_by_itself_at_60(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	await _hold(60.0)
	assert_eq(player.current_state(), Player.STATE_CHARGE)
	await step()
	assert_eq(action_id(), &"hc")
	assert_almost_eq(_charge_mult(), 1.6, 0.0001)
	await run_to_frame(77.0)
	await step()
	assert_eq(player.current_state(), Player.STATE_GROUNDED, "the button still down starts nothing")


func test_charges_at_uneven_clock_rates() -> void:
	await setup_combat()
	player.clock.set_slow(&"test", 0.9)
	await _hold(30.0)
	assert_eq(player.current_state(), Player.STATE_CHARGE)


func test_multiplier_is_only_for_the_charged_attack() -> void:
	await setup_combat()
	await _hold(50.0)
	await _release_and_step()
	await run_to_frame(77.0)
	await press_and_step(InputActions.LIGHT)
	assert_eq(action_id(), &"l1")
	assert_eq(_charge_mult(), 1.0)


func test_directional_heavies_do_not_charge() -> void:
	await setup_combat()
	for direction: BufferedInput.Direction in [BACK, TOWARD] as Array[BufferedInput.Direction]:
		source.press(InputActions.HEAVY, direction)
		await step(30)
		assert_eq(player.current_state(), Player.STATE_ATTACK)
		player.teleport(Transform3D.IDENTITY)


func test_no_charge_without_a_charged_attack() -> void:
	await setup_combat()
	weapon.actions.erase(&"hc")
	await _hold(30.0)
	assert_eq(action_id(), &"h")
	assert_eq(player.runner.frame(), 30)


func test_the_hold_is_left_by_dash_guard_and_jump_but_not_by_light() -> void:
	await setup_combat()
	await _hold(25.0)
	source.tap(InputActions.LIGHT)
	await step(2)
	assert_eq(player.current_state(), Player.STATE_CHARGE)
	await press_and_step(InputActions.GUARD)
	assert_eq(player.current_state(), Player.STATE_GUARD)
	assert_signal_emitted_with_parameters(player, "charge_ended", [false])
	source.release(InputActions.HEAVY)
	source.release(InputActions.GUARD)
	await step(40)
	assert_eq(action_id(), &"", "a guard drops the charge")


func test_turns_to_the_lock_or_stick_but_not_to_a_soft_target() -> void:
	await setup_combat()
	await _hold(22.0)
	source.aim_direction = Vector3.BACK
	await step(5)
	assert_almost_eq(player.rotation.y, 0.0, 0.001)
	source.move = Vector2(-1.0, 0.0)
	await step(10)
	assert_almost_eq(rad_to_deg(player.rotation.y), 90.0, 0.01)
	source.lock_direction = Vector3.FORWARD
	await step(10)
	assert_almost_eq(player.rotation.y, 0.0, 0.001)
	assert_eq(ground_speed(), 0.0)


func test_a_dash_carries_the_level(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	await _hold(50.0)
	source.tap(InputActions.DASH)
	await step()
	assert_eq(player.current_state(), Player.STATE_DASH)
	assert_true(player.is_charge_carried())
	await step_frames(30.0)
	assert_eq(player.current_state(), Player.STATE_GROUNDED)
	assert_eq(player.charge_level(), 2)
	await _release_and_step()
	assert_eq(action_id(), &"hc")
	assert_eq(player.runner.frame(), 21)
	assert_almost_eq(_charge_mult(), 1.6, 0.0001)


func test_the_count_rests_while_carried() -> void:
	await setup_combat()
	await _hold(40.0)
	source.tap(InputActions.DASH)
	await step(50)
	assert_eq(player.charge_level(), 1)
	await _release_and_step()
	assert_eq(_charge_mult(), 1.0)


func test_a_release_in_the_dash_waits_for_the_attack_frame(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	await _hold(25.0)
	source.tap(InputActions.DASH)
	await step_frames(3.0)
	source.release(InputActions.HEAVY)
	await step_frames(6.0)
	assert_eq(player.dash_frame(), 9)
	await step()
	assert_eq(action_id(), &"hc", "from the frame on which a dash attack could begin")


func test_a_release_in_the_air_waits_for_the_ground(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	await _hold(25.0)
	source.tap(InputActions.JUMP)
	await step_frames(10.0)
	source.release(InputActions.HEAVY)
	while not player.motor.grounded:
		assert_eq(action_id(), &"")
		await step()
	await step()
	assert_eq(action_id(), &"hc")


func test_a_second_evade_ends_it() -> void:
	await setup_combat()
	for pair: Array in [
		[InputActions.DASH, InputActions.DASH], [InputActions.JUMP, InputActions.JUMP],
		[InputActions.DASH, InputActions.JUMP], [InputActions.JUMP, InputActions.DASH],
	] as Array[Array]:
		await _hold(25.0)
		source.tap(pair[0])
		await step(22)
		assert_eq(player.charge_level(), 1, str(pair))
		source.tap(pair[1])
		await step()
		assert_eq(player.charge_level(), 0, str(pair))
		await _release_and_step()
		await step(60)
		assert_eq(action_id(), &"", str(pair))


func test_60_frames_without_release_end_it(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	await _hold(25.0)
	source.tap(InputActions.DASH)
	await step_frames(59.0)
	assert_eq(player.charge_level(), 1)
	await step_frames(1.0)
	assert_eq(player.charge_level(), 0)
	await _release_and_step()
	assert_eq(action_id(), &"")


func test_a_hit_ends_the_hold_and_the_carried_charge() -> void:
	await setup_combat()
	var enemy: DummyActor = add_enemy(Vector3(0.0, 0.0, -3.0))
	for is_carried: bool in [false, true] as Array[bool]:
		await _hold(25.0)
		if is_carried:
			source.tap(InputActions.DASH)
			await step(25)
		apply(hit_event(enemy, player, HitResult.Outcome.HIT, HitData.Reaction.FLINCH, 14.0))
		assert_eq(player.charge_level(), 0)
		await _release_and_step()
		await step(20)
		assert_eq(player.current_state(), Player.STATE_GROUNDED)


func test_another_attack_drops_the_carried_charge() -> void:
	await setup_combat()
	await _hold(25.0)
	source.tap(InputActions.DASH)
	await step(22)
	await press_and_step(InputActions.LIGHT)
	assert_eq(action_id(), &"l1")
	assert_eq(player.charge_level(), 0)


func test_riposte_halves_what_the_hold_has_left() -> void:
	await setup_combat()
	await _hold(25.0)
	source.tap(InputActions.DASH)
	await step(22)
	defense.riposte = true
	await _release_and_step()
	assert_eq(player.runner.frame(), 30, "20 held, 9 of 18 skipped")
	assert_false(defense.riposte)


func test_the_charged_attack_is_committed() -> void:
	await setup_combat()
	await _hold(25.0)
	await _release_and_step()
	for action: StringName in [InputActions.DASH, InputActions.GUARD, InputActions.JUMP] as Array[StringName]:
		source.tap(action)
		await step(4)
		assert_eq(action_id(), &"hc", action)
	await run_to_frame(51.0)
	await press_and_step(InputActions.DASH)
	assert_eq(player.current_state(), Player.STATE_DASH, "8 frames after Active")
