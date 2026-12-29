extends EnemyTestCase


func test_levy_approaches_waits_and_attacks_within_reach() -> void:
	await setup(LEVY, Vector3(0.0, 0.0, -9.0))
	assert_eq(enemy.current_state(), Enemy.STATE_APPROACH)
	var seen: Array[StringName] = []
	var distances: Array[float] = []
	enemy.state_changed.connect(func(_before: StringName, now: StringName) -> void:
		seen.append(now)
		if now == Enemy.STATE_ATTACK:
			distances.append(enemy.to_target().length()))
	await step(900)
	gut.p(seen)
	assert_eq(seen.slice(0, 3), [Enemy.STATE_CIRCLE, Enemy.STATE_APPROACH, Enemy.STATE_ATTACK] as Array[StringName])
	assert_gt(distances.size(), 2)
	for distance: float in distances:
		assert_lt(distance, 2.61)


func test_out_of_sight_out_of_mind() -> void:
	await setup(LEVY, Vector3(0.0, 0.0, -13.0))
	await step(60)
	assert_eq(enemy.current_state(), Enemy.STATE_IDLE)
	assert_almost_eq(enemy.global_position.z, 0.0, 0.01)


func test_levy_backs_off_when_crowded() -> void:
	await setup(LEVY, Vector3(0.0, 0.0, -1.0))
	await step(40)
	assert_eq(enemy.current_state(), Enemy.STATE_CIRCLE)
	assert_gt(enemy.to_target().length(), 1.6)


func test_tracking_stops_eight_frames_before_active(hz: int = use_parameters([60, 120])) -> void:
	await setup(LEVY, Vector3(0.0, 0.0, -2.0), hz)
	assert_gt(await ticks_until(state_is(Enemy.STATE_ATTACK), 800), 0)
	var action: ActionData = enemy.runner.action
	var last_turn: float = 0.0
	var turned: float = 0.0
	while enemy.runner.is_running() and enemy.runner.elapsed < action.last_active_frame():
		opponent.global_position = opponent.global_position.rotated(Vector3.UP, 0.02)
		var yaw: float = enemy.global_rotation.y
		await step()
		if not is_equal_approx(yaw, enemy.global_rotation.y):
			last_turn = enemy.runner.elapsed
			turned += absf(angle_difference(yaw, enemy.global_rotation.y))
	assert_gt(turned, 0.1, "it does aim during the telegraph")
	assert_almost_eq(last_turn, action.startup_frames - 8.0, 0.01)


func test_aim_never_exceeds_the_turn_limit() -> void:
	await setup(LEVY, Vector3(0.0, 0.0, -2.0))
	assert_gt(await ticks_until(state_is(Enemy.STATE_ATTACK), 400), 0)
	var yaw: float = enemy.global_rotation.y
	opponent.global_position = enemy.global_position + enemy.global_basis.z * 2.0
	await step(40)
	assert_between(rad_to_deg(absf(angle_difference(yaw, enemy.global_rotation.y))), 50.0, 60.1)


func test_slow_of_a_perfect_dodge_slows_the_attack(hz: int = use_parameters([60, 120])) -> void:
	await setup(SPARRING, Vector3(0.0, 0.0, -1.8), hz)
	assert_gt(await ticks_until(state_is(Enemy.STATE_ATTACK), 400), 0)
	var before: float = enemy.runner.elapsed
	enemy.clock.add_timed_slow(&"perfect_dodge", 0.3, 24.0)
	await step(roundi(24.0 * CombatClock.ticks_per_frame()))
	assert_almost_eq(enemy.runner.elapsed - before, 7.2, 0.01)
	enemy.clock.add_hitstop(5.0)
	await step(roundi(5.0 * CombatClock.ticks_per_frame()))
	assert_almost_eq(enemy.runner.elapsed - before, 7.2, 0.01, "frozen")


func test_attack_step_covers_the_authored_way_or_ends_at_the_target() -> void:
	await setup(LEVY, Vector3(0.0, 0.0, -2.2))
	assert_gt(await ticks_until(state_is(Enemy.STATE_ATTACK), 400), 0)
	assert_gt(await ticks_until(func() -> bool: return not enemy.runner.is_running(), 200), 0)
	assert_gt(enemy.to_target().length(), enemy.body_radius_m + opponent.body_radius_m - 0.01)


func test_same_seed_same_behaviour() -> void:
	var traces: Array[String] = []
	for random_seed: int in [7, 7, 8]:
		await setup(LEVY, Vector3(0.0, 0.0, -6.0), 60, random_seed)
		var trace := PackedStringArray()
		for i: int in 500:
			await step()
			trace.append("%s %.4v" % [enemy.current_state(), enemy.global_position])
		traces.append("\n".join(trace))
		enemy.free()
		opponent.free()
		director.free()
	assert_true(traces[0] == traces[1], "repeatable")
	assert_false(traces[0] == traces[2], "the seed matters")


func test_runs_the_same_without_visual() -> void:
	var traces: Array[String] = []
	for has_visual: bool in [true, false]:
		await setup(LEVY, Vector3(0.0, 0.0, -4.0))
		if not has_visual:
			enemy.get_node("Visual").free()
		var trace := PackedStringArray()
		for i: int in 300:
			if i == 150:
				enemy.on_hit_received(make_launch())
			await step()
			trace.append("%s %.4v" % [enemy.current_state(), enemy.global_position])
		traces.append("\n".join(trace))
		enemy.free()
		opponent.free()
		director.free()
	assert_true(traces[0] == traces[1])


func test_scene_follows_the_actor_contract() -> void:
	for scene: PackedScene in [LEVY, TRAINING, SPARRING]:
		var actor: Enemy = scene.instantiate()
		add_child_autofree(actor)
		var hurtbox: Area3D = actor.get_node("Hurtbox")
		assert_eq(hurtbox.collision_layer, CombatActor.HURTBOX_LAYER)
		assert_eq(hurtbox.collision_mask, 0)
		assert_false(hurtbox.monitoring)
		assert_true(hurtbox.monitorable)
		assert_eq(hurtbox.owner, actor)
		assert_eq(actor.collision_layer, 4)
		assert_eq(actor.collision_mask, 1)
		assert_eq(actor.team, CombatActor.Team.ENEMY)
