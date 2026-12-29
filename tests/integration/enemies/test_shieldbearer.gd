extends EnemyTestCase

const BEFORE_ME := Vector3(0.0, 0.0, -1.5)
const BEHIND_ME := Vector3(0.0, 0.0, 1.5)


## A hit that goes through the resolver like a real one.
func _strike(stagger: float, flags: int = 0, power: float = 40.0, reaction: HitData.Reaction = HitData.Reaction.FLINCH) -> HitEvent:
	var event: HitEvent = make_hit(reaction)
	event.request.hit.power = power
	event.request.hit.stagger = stagger
	event.request.hit.flags = flags
	event.result = HitResolver.resolve(event.request, enemy.defence_against(event), DEFENSE)
	enemy.on_hit_received(event)
	return event


func test_has_the_designed_values() -> void:
	await setup(SHIELDBEARER)
	assert_eq([enemy.health.current, enemy.poise.current], [300.0, 30.0])


func test_the_shield_covers_the_front_only() -> void:
	await setup(SHIELDBEARER, BEFORE_ME)
	assert_true(enemy.is_shield_raised())
	assert_eq(_strike(8.0).result.outcome, HitResult.Outcome.GUARDED)
	assert_almost_eq(enemy.health.current, 300.0 - 40.0 * 0.3, 0.01)
	assert_eq(enemy.guard.current, enemy.config.max_guard - 8.0)
	for angle: float in [60.0, -60.0]:
		opponent.global_position = BEFORE_ME.rotated(Vector3.UP, deg_to_rad(angle) + enemy.global_rotation.y)
		assert_true(enemy.defence_against(make_hit(HitData.Reaction.FLINCH)).is_shielded, str(angle))
	for angle: float in [80.0, -80.0, 180.0]:
		opponent.global_position = BEFORE_ME.rotated(Vector3.UP, deg_to_rad(angle) + enemy.global_rotation.y)
		assert_false(enemy.defence_against(make_hit(HitData.Reaction.FLINCH)).is_shielded, str(angle))


func test_guard_crush_counts_twice_and_one_condemn_breaks_it() -> void:
	await setup(SHIELDBEARER, BEFORE_ME)
	_strike(10.0, HitData.FLAG_GUARD_CRUSH)
	assert_eq(enemy.guard.current, enemy.config.max_guard - 20.0)
	enemy.guard.refill()
	# Stagger of GS-HC, Weapon Bible 2.
	assert_eq(_strike(36.0, HitData.FLAG_GUARD_CRUSH).result.outcome, HitResult.Outcome.GUARD_BROKEN)
	assert_true(enemy.is_broken())


func test_the_break_lasts_90_frames_whatever_hits_it(p: Array = use_parameters([[60, false], [120, false], [60, true]])) -> void:
	await setup(SHIELDBEARER, BEFORE_ME, p[0])
	make_tough()
	_strike(100.0)
	assert_eq(enemy.current_state(), Enemy.STATE_REACTION)
	var ticks: int = 0
	while enemy.is_broken() and ticks < 400:
		if p[1] and ticks in [20, 50]:
			assert_eq(_strike(40.0).result.outcome, HitResult.Outcome.HIT, "the shield is down")
		assert_true(enemy.can_be_severed())
		assert_eq(enemy.current_state(), Enemy.STATE_REACTION)
		await step()
		ticks += 1
	# The first of the 90 frames is played in the tick after the hit.
	assert_eq(ticks, roundi(90.0 * CombatClock.ticks_per_frame()))
	await step(2)
	assert_true(enemy.is_shield_raised())
	assert_eq(enemy.guard.current, enemy.config.max_guard)


func test_broken_takes_a_quarter_more() -> void:
	await setup(SHIELDBEARER, BEFORE_ME)
	_strike(100.0)
	assert_almost_eq(_strike(1.0).result.damage, 50.0, 0.001)


func test_the_shield_opens_before_its_own_attack_hits() -> void:
	await setup(SHIELDBEARER, Vector3(0.0, 0.0, -2.0))
	assert_gt(await ticks_until(state_is(Enemy.STATE_ATTACK), 600), 0)
	assert_true(enemy.is_shield_raised())
	var opened: float = -1.0
	while enemy.runner.is_running():
		if opened < 0.0 and not enemy.is_shield_raised():
			opened = enemy.runner.elapsed
		if opened >= 0.0:
			assert_false(enemy.is_shield_raised())
		var startup: int = enemy.runner.action.startup_frames
		assert_true(opened >= 0.0 or enemy.runner.elapsed < startup)
		await step()
	assert_gt(opened, 10.0)


func test_a_launcher_does_nothing_to_a_raised_shield_and_all_to_a_broken_one() -> void:
	await setup(SHIELDBEARER, BEFORE_ME)
	make_tough()
	_strike(14.0, HitData.FLAG_LAUNCH, 58.0, HitData.Reaction.LAUNCH)
	assert_ne(enemy.current_state(), Enemy.STATE_LAUNCHED)
	_strike(100.0)
	_strike(40.0, HitData.FLAG_LAUNCH, 58.0, HitData.Reaction.LAUNCH)
	assert_eq(enemy.current_state(), Enemy.STATE_LAUNCHED)


## It turns slowly, so walking around it is an answer.
func test_can_be_flanked() -> void:
	await setup(SHIELDBEARER, BEFORE_ME)
	var seen: int = 0
	for i: int in 60:
		opponent.global_position = opponent.global_position.rotated(Vector3.UP, 6.5 / 60.0 / 1.5)
		await step()
		seen += 0 if enemy.defence_against(make_hit(HitData.Reaction.FLINCH)).is_shielded else 1
	assert_gt(seen, 5)


func test_shown_shield_follows_the_real_one() -> void:
	await setup(SHIELDBEARER, BEFORE_ME)
	var shield: EnemyShieldVisual = enemy.get_node("Visual/Body/Shield")
	await wait_process_frames(30)
	assert_almost_eq(shield.position, shield.raised.origin, Vector3.ONE * 0.02)
	_strike(100.0)
	await wait_process_frames(30)
	assert_almost_eq(shield.position, shield.broken.origin, Vector3.ONE * 0.02)
