extends EnemyTestCase
## The victim's side of the Sever contract (Phase 3 plan).

const BEFORE_ME := Vector3(0.0, 0.0, -1.5)
const KINDS: Array = [LEVY, SHIELDBEARER, LANCER]


func _weaken() -> void:
	enemy.health.take(enemy.health.maximum * 0.81)


func _bar() -> HealthBar3D:
	return enemy.get_node("Visual/HealthBar")


func test_broken_from_a_fifth_of_the_health_on(scene: PackedScene = use_parameters(KINDS)) -> void:
	await setup(scene, BEFORE_ME)
	enemy.health.take(enemy.health.maximum * 0.79)
	assert_false(enemy.is_broken())
	enemy.health.take(enemy.health.maximum * 0.01)
	assert_true(enemy.is_broken())
	assert_true(enemy.can_be_severed())
	assert_true(enemy.defence_against(make_hit(HitData.Reaction.FLINCH)).is_broken)
	enemy.health.take(1000.0)
	assert_false(enemy.is_broken(), "the dead are not broken")


func test_dummies_never_break() -> void:
	await setup(TRAINING, BEFORE_ME)
	enemy.health.take(990.0)
	assert_false(enemy.is_broken())


func test_a_weak_enemy_fights_on() -> void:
	await setup(LEVY, Vector3(0.0, 0.0, -2.0))
	_weaken()
	assert_gt(await ticks_until(state_is(Enemy.STATE_ATTACK), 600), 0)


func test_cannot_be_severed_in_the_air_or_when_well() -> void:
	await setup(LEVY, BEFORE_ME)
	enemy.begin_sever(opponent)
	assert_false(enemy.is_severed_by(opponent), "not broken")
	_weaken()
	enemy.on_hit_received(make_launch())
	await step(10)
	assert_false(enemy.can_be_severed())


func test_a_completed_sever_kills_once() -> void:
	await setup(LEVY, BEFORE_ME)
	_weaken()
	watch_signals(enemy)
	enemy.begin_sever(opponent)
	assert_true(enemy.is_severed_by(opponent))
	assert_false(enemy.can_be_severed(), "not twice")
	assert_true(enemy.defence_against(make_hit(HitData.Reaction.FLINCH)).is_immune)
	var place: Vector3 = enemy.global_position
	await step(45)
	assert_almost_eq(enemy.global_position, place, Vector3.ONE * 0.001)
	enemy.end_sever(opponent, true)
	assert_true(enemy.is_dead())
	assert_eq(enemy.current_state(), Enemy.STATE_DEAD)
	assert_false((enemy.get_node("TargetPoint") as TargetPoint).is_targetable())
	enemy.end_sever(opponent, true)
	assert_signal_emit_count(enemy, "died", 1)
	assert_signal_emit_count(enemy, "defeated", 1)
	enemy.respawn(Transform3D.IDENTITY)
	assert_false(enemy.defense.snapshot().is_immune)


func test_a_stopped_sever_lets_it_go_on() -> void:
	await setup(LEVY, Vector3(0.0, 0.0, -2.0))
	_weaken()
	enemy.begin_sever(opponent)
	await step(10)
	enemy.end_sever(opponent, false)
	assert_false(enemy.is_dead())
	assert_false(enemy.defense.snapshot().is_immune)
	assert_gt(await ticks_until(state_is(Enemy.STATE_ATTACK), 600), 0)


func test_only_the_one_who_began_may_end_it() -> void:
	await setup(LEVY, BEFORE_ME)
	_weaken()
	var other := FakeOpponent.new()
	add_child_autofree(other)
	enemy.begin_sever(opponent)
	enemy.end_sever(other, true)
	assert_false(enemy.is_dead())
	assert_true(enemy.is_severed_by(opponent))


func test_an_attacker_that_vanishes_releases_it(how: String = use_parameters(["freed", "dead", "left"])) -> void:
	await setup(LEVY, BEFORE_ME)
	_weaken()
	enemy.begin_sever(opponent)
	await step(5)
	match how:
		"freed":
			opponent.free()
		"dead":
			opponent.health.take(1.0e6)
		"left":
			director.remove_actor(opponent)
	await step(3)
	assert_ne(enemy.current_state(), Enemy.STATE_SEVERED)
	assert_false(enemy.defense.snapshot().is_immune)
	assert_false(enemy.is_dead())


## What the attacker sees when its victim is taken away.
func test_a_victim_that_leaves_says_so() -> void:
	await setup(LEVY, BEFORE_ME)
	_weaken()
	enemy.begin_sever(opponent)
	enemy.leave_fight()
	assert_false(enemy.is_severed_by(opponent))
	enemy.end_sever(opponent, true)
	assert_false(enemy.is_dead())


func test_sever_ends_its_attack_and_frees_the_token() -> void:
	await setup(LEVY, Vector3(0.0, 0.0, -2.0))
	_weaken()
	assert_gt(await ticks_until(state_is(Enemy.STATE_ATTACK), 600), 0)
	assert_eq(director.context.tokens.count(), 1)
	enemy.begin_sever(opponent)
	assert_false(enemy.runner.is_running())
	assert_eq(director.context.tokens.count(), 0)


func test_the_cracked_diamond_shows_broken_until_it_ends() -> void:
	await setup(LEVY, BEFORE_ME)
	var mark: MeshInstance3D = _bar().get_node("BrokenMark")
	assert_false(mark.is_visible_in_tree())
	enemy.on_hit_received(make_hit(HitData.Reaction.FLINCH, 14.0, 0.0, 150.0))
	assert_true(mark.is_visible_in_tree())
	for i: int in 20:
		_bar()._process(1.0)
	assert_true(mark.is_visible_in_tree(), "does not fade while it lasts")
	enemy.respawn(Transform3D.IDENTITY)
	assert_false(mark.is_visible_in_tree())
