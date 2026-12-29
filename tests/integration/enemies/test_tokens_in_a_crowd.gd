extends EnemyTestCase
## Fairness rule 6 with real enemies, and what those do who have to wait.


class Watcher extends FakeOpponent:
	var yaw: float = 0.0

	func view_yaw() -> float:
		return yaw


var crowd: Array[Enemy] = []


func _crowd(scenes: Array, radius_m: float) -> void:
	await setup(LEVY, Vector3.ZERO)
	enemy.free()
	make_player_tough()
	crowd = []
	for i: int in scenes.size():
		crowd.append(add_enemy(scenes[i], Vector3(0.0, 0.0, -radius_m).rotated(Vector3.UP, TAU * i / scenes.size())))
	await step(2)


func make_player_tough() -> void:
	opponent.health.maximum = 1.0e9
	opponent.health.refill()


func _attackers() -> int:
	return crowd.filter(func(who: Enemy) -> bool: return who.current_state() == Enemy.STATE_ATTACK).size()


func _swap_opponent(place: Vector3) -> Watcher:
	director.remove_actor(opponent)
	opponent.free()
	var watcher := Watcher.new()
	watcher.position = place
	add_child_autofree(watcher)
	opponent = watcher
	director.add_actor(watcher)
	return watcher


func test_two_at_most_and_everyone_gets_a_turn(p: Array = use_parameters([
		[1, 60], [2, 60], [3, 120]])) -> void:
	await _crowd([LEVY, LEVY, SHIELDBEARER, LEVY, LANCER, LEVY, LEVY, LEVY], 7.0)
	Engine.physics_ticks_per_second = p[1]
	director.context.tokens.limit = p[0]
	var attacks: Dictionary[CombatActor, int] = {}
	director.context.action_started.connect(func(who: CombatActor, _action: ActionData) -> void:
		attacks[who] = attacks.get(who, 0) + 1)
	var most: int = 0
	for i: int in 2000 * p[1] / 60:
		await step()
		most = maxi(most, _attackers())
		if _attackers() != director.context.tokens.count():
			fail_test("tokens and attackers differ in tick %d" % i)
			return
	gut.p("TOKENS limit=%d hz=%d: attacks per enemy %s" % [p[0], p[1], attacks.values()])
	assert_eq(most, p[0])
	assert_eq(attacks.size(), crowd.size(), "nobody waits forever")


## "Circle and keep pressure instead of standing still".
func test_the_others_stay_in_motion_and_close() -> void:
	await _crowd([LEVY, LEVY, LEVY, LEVY, LEVY, LEVY, LEVY, LEVY], 7.0)
	await step(240)
	var still: int = 0
	var samples: int = 0
	var farthest: float = 0.0
	for i: int in 60:
		var before: Array[Vector3] = []
		for who: Enemy in crowd:
			before.append(who.global_position)
		await step(20)
		for k: int in crowd.size():
			if crowd[k].current_state() in [Enemy.STATE_CIRCLE, Enemy.STATE_APPROACH, Enemy.STATE_IDLE]:
				samples += 1
				still += 1 if crowd[k].global_position.distance_to(before[k]) < 0.1 else 0
				farthest = maxf(farthest, crowd[k].to_target().length())
	gut.p("WAITING: %d of %d samples of 20 frames without movement, farthest %.1f m" % [still, samples, farthest])
	assert_lt(float(still) / samples, 0.1)
	assert_lt(farthest, 6.0)


func test_the_token_comes_back_however_the_attack_ends(how: String = use_parameters([
		"completed", "flinch", "launch", "dead", "respawned", "left", "freed"])) -> void:
	await setup(LEVY, Vector3(0.0, 0.0, -2.0))
	var tokens: AttackTokens = director.context.tokens
	assert_gt(await ticks_until(state_is(Enemy.STATE_ATTACK), 600), 0)
	assert_eq(tokens.count(), 1)
	match how:
		"completed":
			assert_gt(await ticks_until(func() -> bool: return enemy.current_state() != Enemy.STATE_ATTACK, 200), 0)
		"flinch":
			enemy.on_hit_received(make_hit(HitData.Reaction.FLINCH, 14.0))
		"launch":
			enemy.on_hit_received(make_launch())
		"dead":
			enemy.on_hit_received(make_hit(HitData.Reaction.FLINCH, 14.0, 0.0, 1.0e6))
		"respawned":
			enemy.respawn(Transform3D.IDENTITY)
		"left":
			enemy.leave_fight()
		"freed":
			enemy.free()
	assert_eq(tokens.count(), 0)


func test_no_attack_from_behind_the_camera(distance_m: float = use_parameters([2.0, 5.5, 8.0])) -> void:
	await setup(LANCER, FAR)
	var watcher: Watcher = _swap_opponent(Vector3.ZERO)
	enemy.respawn(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, distance_m)))
	var starts: Array[bool] = []
	director.context.action_started.connect(func(who: CombatActor, _action: ActionData) -> void:
		starts.append(AttackTokens.is_in_view(who.global_position, watcher.global_position, watcher.yaw)))
	await step(900)
	assert_gt(starts.size(), 0, "it walks into view and attacks there")
	assert_does_not_have(starts, false)


## Kael turns away all the time: whoever is off the screen waits.
func test_a_turning_view_never_sees_an_attack_start_outside() -> void:
	await _crowd([LEVY, LANCER, LEVY, LEVY, LANCER, LEVY], 7.0)
	var watcher: Watcher = _swap_opponent(Vector3.ZERO)
	var starts: Array[bool] = []
	director.context.action_started.connect(func(who: CombatActor, _action: ActionData) -> void:
		starts.append(AttackTokens.is_in_view(who.global_position, watcher.global_position, watcher.yaw)))
	for i: int in 1500:
		watcher.yaw += 0.02
		await step()
	assert_gt(starts.size(), 8)
	assert_does_not_have(starts, false)
