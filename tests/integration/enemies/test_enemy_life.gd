extends EnemyTestCase

const BEFORE_ME := Vector3(0.0, 0.0, -1.5)


func test_levy_has_the_designed_values() -> void:
	await setup(LEVY)
	assert_eq(enemy.health.current, 180.0)
	assert_eq(enemy.poise.current, 10.0)


func test_death_ends_the_lock_and_the_attack() -> void:
	await setup(LEVY, BEFORE_ME)
	watch_signals(enemy)
	var point: TargetPoint = enemy.get_node("TargetPoint")
	assert_gt(await ticks_until(state_is(Enemy.STATE_ATTACK), 400), 0)
	enemy.on_hit_received(make_hit(HitData.Reaction.FLINCH, 14.0, 0.5, 500.0))
	assert_eq(enemy.current_state(), Enemy.STATE_DEAD)
	assert_false(point.is_targetable())
	assert_false(enemy.runner.is_running())
	assert_signal_emit_count(enemy, "defeated", 1)
	assert_signal_emit_count(enemy, "died", 1)
	await step(60)
	assert_eq(enemy.current_state(), Enemy.STATE_DEAD)


func test_killed_in_the_air_falls_to_the_ground() -> void:
	await setup(LEVY, BEFORE_ME)
	enemy.on_hit_received(make_launch())
	await step(25)
	enemy.on_hit_received(make_hit(HitData.Reaction.FLINCH, 14.0, 0.5, 500.0))
	await step(60)
	assert_almost_eq(enemy.global_position.y, 0.0, 0.02)


func test_respawn_makes_it_new() -> void:
	await setup(LEVY, BEFORE_ME)
	enemy.on_hit_received(make_hit(HitData.Reaction.FLINCH, 14.0, 0.0, 500.0))
	await step(5)
	var place := Transform3D(Basis(Vector3.UP, 1.0), Vector3(20.0, 0.0, 0.0))
	enemy.respawn(place)
	assert_eq(enemy.health.current, 180.0)
	assert_eq(enemy.current_state(), Enemy.STATE_IDLE)
	assert_true((enemy.get_node("TargetPoint") as TargetPoint).is_targetable())
	await step(3)
	assert_almost_eq(enemy.global_position, place.origin, Vector3.ONE * 0.02)
	enemy.on_hit_received(make_hit(HitData.Reaction.FLINCH, 14.0, 0.0, 500.0))
	assert_eq(enemy.current_state(), Enemy.STATE_DEAD, "can die again")
	assert_false((enemy.get_node("TargetPoint") as TargetPoint).is_targetable())


func test_respawned_enemy_can_be_locked_again() -> void:
	await setup(LEVY, BEFORE_ME)
	var service := TargetingService.new()
	service.config = load("res://data/camera/camera_config.tres")
	add_child_autofree(service)
	service.toggle_lock(BEFORE_ME, BEFORE_ME + Vector3.UP, Vector3.BACK)
	assert_not_null(service.locked_target())
	enemy.on_hit_received(make_hit(HitData.Reaction.FLINCH, 14.0, 0.0, 500.0))
	assert_null(service.locked_target())
	enemy.respawn(Transform3D.IDENTITY)
	service.toggle_lock(BEFORE_ME, BEFORE_ME + Vector3.UP, Vector3.BACK)
	assert_eq(service.locked_target(), enemy.get_node("TargetPoint"))


func test_dummy_returns_and_refills() -> void:
	await setup(TRAINING, BEFORE_ME)
	enemy.on_hit_received(make_hit(HitData.Reaction.STUMBLE, 24.0, 1.5, 300.0))
	await step(30)
	assert_gt(enemy.global_position.z, 1.4)
	assert_eq(enemy.health.current, 700.0)
	await step(200)
	assert_almost_eq(enemy.global_position.z, 0.0, 0.06)
	assert_eq(enemy.health.current, 1000.0)
	assert_almost_eq(enemy.global_rotation.y, 0.0, 0.01)


func test_dummy_never_dies() -> void:
	await setup(TRAINING, BEFORE_ME)
	for i: int in 30:
		enemy.on_hit_received(make_hit(HitData.Reaction.FLINCH, 14.0, 0.0, 150.0))
	enemy.on_hit_received(make_hit(HitData.Reaction.FLINCH, 14.0, 0.0, 99999.0))
	assert_false(enemy.is_dead())
	assert_ne(enemy.current_state(), Enemy.STATE_DEAD)


func test_sparring_dummy_cycles_its_attacks_in_place() -> void:
	await setup(SPARRING, Vector3(0.0, 0.0, -1.9))
	var started: Array[StringName] = []
	var gaps: Array[int] = []
	director.context.action_started.connect(func(_who: CombatActor, action: ActionData) -> void:
		started.append(action.id)
		gaps.append(Engine.get_physics_frames()))
	await step(1000)
	assert_eq(started.slice(0, 5), [&"spar_normal", &"spar_crushing", &"spar_unparryable", &"spar_clash", &"spar_normal"] as Array[StringName])
	assert_eq(gaps[4] - gaps[0], gaps[5] - gaps[1], "fixed rhythm")
	assert_almost_eq(enemy.global_position, Vector3.ZERO, Vector3.ONE * 0.02)


func test_sparring_dummy_waits_when_nobody_is_in_reach() -> void:
	await setup(SPARRING, Vector3(3.0, 0.0, 0.0))
	await step(300)
	assert_eq(enemy.current_state(), Enemy.STATE_IDLE)
	assert_almost_eq(rad_to_deg(enemy.global_rotation.y), -90.0, 0.5, "but it watches")
