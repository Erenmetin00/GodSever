extends PlayerCombatTestCase


## Jumps and lets `frames` pass.
func _jump(frames: float = 12.0) -> void:
	source.press(InputActions.JUMP)
	await step_frames(frames)


func test_aerial_light_holds_height_then_falls(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	await _jump()
	var height: float = player.global_position.y
	source.press(InputActions.LIGHT)
	await step_frames(10.0)
	assert_eq(action_id(), &"al1")
	assert_almost_eq(player.global_position.y, height, 0.0001)
	await step_frames(4.0)
	# From rest for 4 frames at 46.25 m/s2.
	assert_almost_eq(player.global_position.y, height - 0.5 * 46.25 * pow(4.0 / 60.0, 2.0), 0.001)


func test_landing_ends_an_aerial_attack() -> void:
	await setup_combat()
	await _jump(2.0)
	await press_and_step(InputActions.LIGHT)
	while not player.motor.grounded:
		await step()
	assert_eq(action_id(), &"")
	assert_eq(player.current_state(), Player.STATE_GROUNDED)
	assert_signal_emit_count(player, "landed", 1)


func test_aerial_string_and_its_end() -> void:
	await setup_combat(60, Vector3(0.0, 60.0, 0.0), false)
	var seen: Array[StringName] = []
	for tick: int in 110:
		source.tap(InputActions.LIGHT)
		await step()
		if seen.is_empty() or seen[-1] != action_id():
			seen.append(action_id())
	assert_eq(seen, [&"al1", &"al2", &"al3", &""] as Array[StringName], "once per airtime")
	source.press(InputActions.JUMP)
	await step()
	await press_and_step(InputActions.LIGHT)
	assert_eq(action_id(), &"al1", "again after the double jump")


func test_landing_gives_the_string_back() -> void:
	await setup_combat()
	for airtime: int in 2:
		await _jump(20.0)
		await press_and_step(InputActions.LIGHT)
		assert_eq(action_id(), &"al1")
		await step(60)
		assert_eq(player.current_state(), Player.STATE_GROUNDED)


func test_an_impossible_heavy_in_the_air_blocks_nothing_and_survives_a_landing() -> void:
	await setup_combat()
	weapon.actions.erase(&"ah")
	await _jump()
	await press_and_step(InputActions.HEAVY)
	assert_eq(player.current_state(), Player.STATE_AIRBORNE)
	await press_and_step(InputActions.DASH)
	assert_eq(player.current_state(), Player.STATE_DASH)
	await step(17)
	while player.velocity.y > -10.0:
		await step()
	source.press(InputActions.HEAVY)
	await step(9)
	assert_eq(action_id(), &"h", "pressed shortly before touching the ground")


func test_guard_is_not_available_in_the_air() -> void:
	await setup_combat()
	await _jump()
	await press_and_step(InputActions.GUARD)
	assert_eq(player.current_state(), Player.STATE_AIRBORNE)


func test_air_dash_leads_into_the_aerial_string_after_its_iframes() -> void:
	await setup_combat(60, Vector3(0.0, 60.0, 0.0), false)
	source.press(InputActions.LIGHT)
	await press_and_step(InputActions.DASH)
	await step(6)
	assert_eq(player.dash_frame(), 7)
	await step()
	assert_eq(action_id(), &"al1")


## Launches the enemy with BH at the first active frame, with 7f hitstop, and holds Back like a player would.
func _launch(enemy: DummyActor, reaction: HitData.Reaction) -> void:
	source.move = Vector2(0.0, -1.0)
	await press_and_step(InputActions.HEAVY, BACK)
	await run_to_frame(16.0)
	apply(hit_event(player, enemy, HitResult.Outcome.HIT, reaction), 7.0)


func test_aerial_pursuit_reaches_the_launched_enemy(
	p: Array = use_parameters([[60, 1.2], [60, 3.0], [120, 1.2], [120, 3.0]])
) -> void:
	await setup_combat(p[0])
	var enemy: DummyActor = add_enemy(Vector3(0.0, 0.0, -p[1]))
	await _launch(enemy, HitData.Reaction.LAUNCH)
	source.press(InputActions.JUMP)
	while player.current_state() == Player.STATE_ATTACK:
		await step()
	assert_signal_emitted_with_parameters(player, "jumped", [false])
	var peak: float = 0.0
	var worst_gap: float = 0.0
	while player.velocity.y > 0.0:
		await step()
		peak = maxf(peak, player.global_position.y)
		if player.global_position.y > 2.4:
			worst_gap = maxf(worst_gap, absf(enemy.global_position.y - player.global_position.y))
	var reach: float = Motor.horizontal_of(enemy.global_position - player.global_position).length()
	gut.p("MEASURED pursuit from %.1f m @%d Hz: apex %.3f m, height gap %.3f m, distance %.3f m" % [
		p[1], p[0], peak, worst_gap, reach])
	assert_between(peak, 3.2 * 0.98, 3.2 * 1.02)
	assert_lt(worst_gap, 0.5)
	assert_between(reach, 0.8, 1.6)
	await press_and_step(InputActions.LIGHT)
	assert_eq(action_id(), &"al1")
	await run_to_frame(12.0)
	source.press(InputActions.JUMP)
	await step_frames(8.0)
	assert_signal_emitted_with_parameters(player, "jumped", [true])


func test_no_pursuit_when_nobody_was_launched() -> void:
	await setup_combat()
	var enemy: DummyActor = add_enemy(Vector3(0.0, 0.0, -1.5))
	await _launch(enemy, HitData.Reaction.NONE)
	source.press(InputActions.JUMP)
	var peak: float = 0.0
	for tick: int in 45:
		await step()
		peak = maxf(peak, player.global_position.y)
	assert_design(peak, 2.4, "normal jump out of a launcher m")


func test_launcher_that_missed_is_not_jump_cancelled() -> void:
	await setup_combat()
	await press_and_step(InputActions.HEAVY, BACK)
	await run_to_frame(30.0)
	await press_and_step(InputActions.JUMP)
	assert_eq(action_id(), &"bh")
