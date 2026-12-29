extends "res://tests/integration/feedback/feedback_test_case.gd"
## The same fight with and without feedback must end in the same state.


func _fight() -> Array:
	var log: Array = []
	player.runner.request(attack(8))
	enemy.runner.request(attack(24, HitData.AttackClass.CRUSHING))
	for tick: int in 80:
		director.tick()
		if tick in [9, 30, 31, 50]:
			var event: HitEvent = hit_event(O.HIT, "heavy")
			event.result.damage = 100.0
			event.result.hitstop_frames = 6.0
			event.result.reaction = HitData.Reaction.STUMBLE if tick == 31 else HitData.Reaction.NONE
			event.result.reaction_frames = 24.0
			director._apply(event)
		if is_instance_valid(feedback):
			render()
			for actor: CombatActor in [player, enemy]:
				(actor.get_node("Visual/BodyView") as ActorBodyView)._physics_process(DELTA)
		for actor: CombatActor in [player, enemy]:
			log.append([actor.global_transform, actor.velocity, actor.runner.elapsed, actor.health.current,
					actor.clock.current_scale(), actor.local_frames])
	log.append(director.context.random.randi())
	return log


func _run(has_feedback: bool) -> Array:
	director.remove_actor(player)
	director.remove_actor(enemy)
	player = add_actor(CombatActor.Team.PLAYER, Vector3.ZERO)
	enemy = add_actor(CombatActor.Team.ENEMY, Vector3(0.0, 0.0, -2.0))
	director.context.random.seed = 7
	feedback.free()
	if has_feedback:
		add_feedback()
	else:
		player.get_node("Visual").free()
		enemy.get_node("Visual").free()
	return _fight()


func test_same_result_with_and_without_feedback() -> void:
	var seen: Array = _run(true)
	var blind: Array = _run(false)
	assert_gt(seen.size(), 100)
	assert_eq(hash(seen), hash(blind))
	assert_eq(seen, blind)
