extends EnemyTestCase
## The new enemies against the real player: do their attacks reach him, and do the taught answers work?

const PLAYER: PackedScene = preload("res://scenes/player/player.tscn")

var kael: Player
var source: ScriptedIntentSource
var outcomes: Array[HitResult.Outcome] = []
var ids: Array[StringName] = []


## `only` = id of the single attack the enemy may use.
func _duel(scene: PackedScene, only: StringName, distance_m: float) -> void:
	await setup(scene, FAR)
	director.remove_actor(opponent)
	director.remove_actor(enemy)
	enemy.free()
	kael = PLAYER.instantiate()
	source = ScriptedIntentSource.new()
	kael.add_child(source)
	kael.position = Vector3(0.0, 0.0, -distance_m)
	kael.rotation.y = PI
	add_child_autofree(kael)
	enemy = scene.instantiate()
	enemy.config = enemy.config.duplicate()
	var allowed: Array[EnemyAttackData] = []
	for attack: EnemyAttackData in enemy.config.attacks:
		if attack.action.id == only:
			allowed.append(attack)
	enemy.config.attacks = allowed
	add_child_autofree(enemy)
	director.add_actor(kael)
	director.add_actor(enemy)
	outcomes = []
	ids = []
	director.context.hit_resolved.connect(func(event: HitEvent) -> void:
		if event.attacker == enemy:
			outcomes.append(event.result.outcome)
			ids.append(event.action.id))
	await step(3)


## Starts `id` right now, whatever the brain thinks.
func _force(id: StringName) -> void:
	for i: int in 600:
		if enemy.current_state() == Enemy.STATE_ATTACK:
			break
		await step()
	assert_eq(enemy.runner.action.id if enemy.runner.is_running() else &"", id)


func test_every_attack_hits_someone_who_stands_still(p: Array = use_parameters([
		[SHIELDBEARER, &"shieldbearer_swing", 1.0], [SHIELDBEARER, &"shieldbearer_swing", 2.2],
		[SHIELDBEARER, &"shieldbearer_crush", 1.0], [SHIELDBEARER, &"shieldbearer_crush", 2.4],
		[LANCER, &"lancer_thrust", 0.8], [LANCER, &"lancer_thrust", 2.5], [LANCER, &"lancer_thrust", 3.9],
		[LANCER, &"lancer_lunge", 2.8], [LANCER, &"lancer_lunge", 4.0], [LANCER, &"lancer_lunge", 5.8]])) -> void:
	await _duel(p[0], p[1], p[2])
	enemy.config.pause_min_frames = 1.0
	enemy.config.pause_max_frames = 1.0
	enemy.brain.reset()
	await _force(p[1])
	await ticks_until(func() -> bool: return not enemy.runner.is_running(), 200)
	assert_eq(outcomes, [HitResult.Outcome.HIT] as Array[HitResult.Outcome], str(p))


## The Lancer's lesson: straight back is wrong, to the side is right.
func test_the_lunge_catches_a_straight_retreat_but_not_a_side_step(p: Array = use_parameters([
		[Vector2(0.0, -1.0), 3.0, true], [Vector2(0.0, -1.0), 4.2, true],
		[Vector2(1.0, 0.0), 3.0, false], [Vector2(-1.0, 0.0), 4.2, false]])) -> void:
	await _duel(LANCER, &"lancer_lunge", p[1])
	await _force(&"lancer_lunge")
	var start: float = enemy.to_target().length()
	# Kael looks at the Lancer, so "back" is straight away from it.
	var to_lancer: Vector3 = enemy.global_position - kael.global_position
	source.view_yaw = atan2(-to_lancer.x, -to_lancer.z)
	while enemy.runner.is_running():
		var is_late: bool = enemy.runner.elapsed >= enemy.runner.action.startup_frames - 10.0
		source.move = p[0] if (p[0] as Vector2).x == 0.0 or is_late else Vector2.ZERO
		await step()
	gut.p("LUNGE from %.2f m, move %s: %s" % [start, p[0], outcomes])
	assert_eq(outcomes.size() > 0, p[2], str(p))


func test_a_retreat_is_answered_with_the_lunge() -> void:
	await setup(LANCER, Vector3(0.0, 0.0, -3.5))
	enemy.brain.reset()
	var senses := EnemySenses.new()
	senses.has_target = true
	senses.distance_m = 3.5
	for retreat: float in [0.0, 6.5]:
		senses.retreat_mps = retreat
		var lunges: int = 0
		for i: int in 40:
			while enemy.brain.think(senses, 1.0, director.context.random) != EnemyBrain.Want.ATTACK:
				pass
			lunges += 1 if enemy.brain.next_attack().action.id == &"lancer_lunge" else 0
			enemy.brain.attack_started(director.context.random)
		gut.p("LANCER retreat %.1f m/s: %d lunges of 40" % [retreat, lunges])
		if retreat > 0.0:
			assert_eq(lunges, 40)
		else:
			assert_between(lunges, 5, 25)


func test_a_guard_does_not_stop_the_crushing_blow() -> void:
	await _duel(SHIELDBEARER, &"shieldbearer_crush", 2.0)
	await _force(&"shieldbearer_crush")
	source.press(InputActions.GUARD)
	await ticks_until(func() -> bool: return not enemy.runner.is_running(), 200)
	assert_eq(outcomes, [HitResult.Outcome.GUARD_BROKEN] as Array[HitResult.Outcome])


## Real blade against the real shield, through the director.
func test_the_light_string_wears_the_shield_down() -> void:
	await _duel(SHIELDBEARER, &"shieldbearer_swing", 1.8)
	enemy.config.pause_min_frames = 1000.0
	enemy.config.pause_max_frames = 1000.0
	enemy.brain.reset()
	kael.weapon = load("res://data/weapons/greatsword/weapon_greatsword.tres")
	var results: Array[HitResult.Outcome] = []
	director.context.hit_resolved.connect(func(event: HitEvent) -> void: results.append(event.result.outcome))
	for i: int in 60:
		source.press(InputActions.LIGHT)
		source.lock_direction = enemy.global_position - kael.global_position
		await step(5)
		if HitResult.Outcome.GUARD_BROKEN in results:
			break
	gut.p("SHIELD broke with contact %d, health left %.0f" % [results.size(), enemy.health.current])
	assert_eq(results.find(HitResult.Outcome.GUARD_BROKEN), results.size() - 1)
	assert_between(results.size(), 5, 7)
	assert_eq(results.count(HitResult.Outcome.GUARDED), results.size() - 1)


func test_the_lunge_stops_at_a_ledge() -> void:
	await _duel(LANCER, &"lancer_lunge", 5.0)
	# The floor ends 3 m before the Lancer; Kael hovers beyond the edge.
	(get_children().filter(func(node: Node) -> bool: return node is StaticBody3D)[0] as StaticBody3D).position.z = 147.0
	# Off the screen the Lancer would not attack.
	source.view_yaw = PI
	await _force(&"lancer_lunge")
	await ticks_until(func() -> bool: return not enemy.runner.is_running(), 200)
	assert_gt(enemy.global_position.z, -3.0)
	assert_almost_eq(enemy.global_position.y, 0.0, 0.05)
