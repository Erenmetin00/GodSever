extends EnemyTestCase

const BEHIND_ME := Vector3(0.0, 0.0, -1.5)


func test_flinch_and_stumble_last_exactly_their_frames(hz: int = use_parameters([60, 120])) -> void:
	await setup(TRAINING, BEHIND_ME, hz)
	for frames: float in [DEFENSE.flinch_frames, DEFENSE.stumble_frames]:
		enemy.on_hit_received(make_hit(HitData.Reaction.FLINCH, frames))
		assert_eq(enemy.current_state(), Enemy.STATE_REACTION)
		# The state is left at the start of the tick after its last frame.
		var ticks: int = await ticks_until(state_is(Enemy.STATE_IDLE), 200)
		assert_eq(ticks - 1, roundi(frames * CombatClock.ticks_per_frame()), "%s frames at %s Hz" % [frames, hz])


func test_knockdown_then_get_up(hz: int = use_parameters([60, 120])) -> void:
	await setup(TRAINING, BEHIND_ME, hz)
	enemy.on_hit_received(make_hit(HitData.Reaction.KNOCKDOWN, 40.0))
	var down: int = await ticks_until(state_is(Enemy.STATE_GET_UP), 200)
	assert_eq(down - 1, roundi(40.0 * CombatClock.ticks_per_frame()))
	var up: int = await ticks_until(state_is(Enemy.STATE_IDLE), 200)
	assert_eq(up, roundi(enemy.config.get_up_frames * CombatClock.ticks_per_frame()))


func test_knockback_is_exact_and_starts_strong(hz: int = use_parameters([60, 120])) -> void:
	await setup(TRAINING, BEHIND_ME, hz)
	enemy.on_hit_received(make_hit(HitData.Reaction.STUMBLE, 24.0, 1.2))
	await step(roundi(8.0 * CombatClock.ticks_per_frame()) + 1)
	assert_gt(enemy.global_position.z, 1.2 * 0.65, "a third of the time covers most of the way")
	await step(roundi(16.0 * CombatClock.ticks_per_frame()))
	assert_almost_eq(enemy.global_position.z, 1.2, 0.01)
	assert_almost_eq(enemy.global_position.x, 0.0, 0.001)


func test_push_leans_towards_the_swing() -> void:
	await setup(TRAINING, BEHIND_ME)
	var event: HitEvent = make_hit(HitData.Reaction.FLINCH, 14.0, 1.0)
	event.direction = Vector3.RIGHT
	enemy.on_hit_received(event)
	await step(16)
	assert_gt(enemy.global_position.x, 0.2)
	assert_gt(enemy.global_position.z, enemy.global_position.x * 2.0, "still mostly away from the attacker")


func test_hitstop_freezes_and_does_not_shorten_the_reaction() -> void:
	await setup(TRAINING, BEHIND_ME)
	enemy.on_hit_received(make_hit(HitData.Reaction.FLINCH, 14.0, 1.0))
	enemy.clock.add_hitstop(6.0)
	await step(6)
	assert_almost_eq(enemy.global_position.z, 0.0, 0.0001)
	assert_eq(await ticks_until(state_is(Enemy.STATE_IDLE), 100) - 1, 14)


func test_launch_reaches_its_height_and_ends_in_a_knockdown(hz: int = use_parameters([60, 120])) -> void:
	await setup(TRAINING, BEHIND_ME, hz)
	enemy.on_hit_received(make_launch(3.2))
	assert_eq(enemy.current_state(), Enemy.STATE_LAUNCHED)
	var top: float = await highest(roundi(30.0 * CombatClock.ticks_per_frame()))
	assert_almost_eq(top, 3.2, 0.03)
	assert_gt(await ticks_until(state_is(Enemy.STATE_KNOCKDOWN), 200), 0)
	assert_almost_eq(enemy.global_position.y, 0.0, 0.02)
	assert_eq(await ticks_until(state_is(Enemy.STATE_GET_UP), 200), roundi(40.0 * CombatClock.ticks_per_frame()))


func test_string_of_three_air_hits_keeps_the_height(hz: int = use_parameters([60, 120])) -> void:
	await setup(TRAINING, BEHIND_ME, hz)
	enemy.on_hit_received(make_launch(3.2))
	await step(roundi(25.0 * CombatClock.ticks_per_frame()))
	var start: float = enemy.global_position.y
	# Contacts of the Greatsword's aerial string are 17 and 20 frames apart (Weapon Bible 2).
	for gap: float in [17.0, 20.0]:
		enemy.on_hit_received(make_hit(HitData.Reaction.FLINCH, 14.0, 0.2))
		await step(roundi(gap * CombatClock.ticks_per_frame()))
		assert_eq(enemy.current_state(), Enemy.STATE_LAUNCHED)
		assert_gt(enemy.global_position.y, start - 0.5, "within reach of the next hit")


func test_air_hit_holds_for_ten_frames_even_if_poise_holds() -> void:
	await setup(LEVY, BEHIND_ME)
	enemy.on_hit_received(make_launch(3.2))
	await step(35)
	var before: float = enemy.global_position.y
	var event: HitEvent = make_hit(HitData.Reaction.FLINCH, 14.0)
	event.result.stagger = 1.0
	enemy.on_hit_received(event)
	assert_eq(event.result.reaction, HitData.Reaction.NONE, "poise was not broken")
	await step(11)
	assert_almost_eq(enemy.global_position.y, before + enemy.config.air_pop_m, 0.02)


func test_slam_drives_down_fast_into_a_knockdown() -> void:
	await setup(TRAINING, BEHIND_ME)
	enemy.on_hit_received(make_launch(3.2))
	await step(25)
	var event: HitEvent = make_hit(HitData.Reaction.KNOCKDOWN, 40.0)
	event.request.hit.flags = HitData.FLAG_SLAM
	enemy.on_hit_received(event)
	assert_between(await ticks_until(state_is(Enemy.STATE_KNOCKDOWN), 100), 2, 9)


func test_lying_enemy_does_not_stand_up_to_flinch_but_can_be_launched() -> void:
	await setup(TRAINING, BEHIND_ME)
	enemy.on_hit_received(make_hit(HitData.Reaction.KNOCKDOWN, 40.0))
	await step(5)
	enemy.on_hit_received(make_hit(HitData.Reaction.FLINCH, 14.0))
	assert_eq(enemy.current_state(), Enemy.STATE_KNOCKDOWN)
	enemy.on_hit_received(make_launch())
	assert_eq(enemy.current_state(), Enemy.STATE_LAUNCHED)


func test_held_poise_does_not_stop_the_attack_broken_poise_does() -> void:
	await setup(LEVY, Vector3(0.0, 0.0, -2.0))
	assert_gt(await ticks_until(state_is(Enemy.STATE_ATTACK), 400), 0)
	var weak: HitEvent = make_hit(HitData.Reaction.FLINCH, 14.0)
	weak.result.stagger = 8.0
	enemy.on_hit_received(weak)
	assert_eq(enemy.current_state(), Enemy.STATE_ATTACK)
	assert_true(enemy.runner.is_running())
	var second: HitEvent = make_hit(HitData.Reaction.FLINCH, 14.0)
	second.result.stagger = 8.0
	enemy.on_hit_received(second)
	assert_eq(enemy.current_state(), Enemy.STATE_REACTION)
	assert_false(enemy.runner.is_running())
