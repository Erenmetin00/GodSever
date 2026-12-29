extends "res://tests/acceptance/support/phase_3/phase_3_case.gd"
## Combat Design 7.5 rule 6 and I-30: never more than two attackers, none starts outside the view. Eight enemies of all
## kinds stand around a player who looks in one direction. The cone is computed here from Combat Design 12.

const SECONDS: int = 40
const KINDS: Array[String] = ["levy", "lancer", "shieldbearer"]
const CAMERA_M: float = 4.2
const FOV_DEG: float = 70.0
const ASPECT: float = 16.0 / 9.0

var _bench: CombatBench
var _late_starts: Array[String] = []


func crowd(random_seed: int) -> void:
	_bench = await duel(20.0)
	_bench.director.context.random.seed = random_seed
	_bench.director.remove_actor(actor(_bench, "probe"))
	for i: int in 8:
		var enemy: CombatActor = CombatKit.game().enemy(KINDS[i % KINDS.size()])
		var place: Vector3 = Vector3(0.0, 0.0, -4.0).rotated(Vector3.UP, TAU * i / 8.0)
		_bench.add(enemy, StringName("enemy_%d" % i), place, TAU * i / 8.0 + PI)
	await get_tree().physics_frame
	for enemy: CombatActor in _bench.director.context.opponents_of(_bench.player):
		_bench.make_durable(enemy)
	_bench.make_durable(_bench.player)
	_late_starts.clear()
	_bench.director.context.action_started.connect(func(by: CombatActor, _action: ActionData) -> void:
		if by != _bench.player and not is_in_view(by):
			_late_starts.append("%s at %s in tick %d" % [by.name, by.global_position, _bench.tick]))


## The player always looks along -Z here.
func is_in_view(enemy: CombatActor) -> bool:
	var from_camera: Vector3 = enemy.global_position - _bench.player.global_position - Vector3(0.0, 0.0, CAMERA_M)
	var half_width: float = tan(deg_to_rad(FOV_DEG) / 2.0) * ASPECT
	return absf(from_camera.x) <= -from_camera.z * half_width + 0.01


func attackers() -> int:
	return _bench.director.context.opponents_of(_bench.player).filter(
		func(enemy: CombatActor) -> bool: return enemy.runner.is_running()).size()


func test_two_attackers_and_all_on_the_screen(rate: int = use_parameters(RATES)) -> void:
	if not needs([SHIELDBEARER, LANCER]):
		return
	await at_rate(rate)
	for random_seed: int in [1, 2, 3]:
		await crowd(random_seed)
		assert_true(_bench.player.has_method(&"view_yaw"), "the player says where he looks")
		var most: int = 0
		for _i: int in ticks(SECONDS * 20.0):
			_bench.step()
			most = maxi(most, attackers())
		assert_eq(most, 2, "attackers at once, seed %d" % random_seed)
		assert_eq(_late_starts, [] as Array[String], "started outside the view")
		var who: Dictionary[StringName, bool] = {}
		for start: Dictionary in _bench.starts:
			who[start.actor] = true
		gut.p("TOKENS %d Hz seed %d: %d attacks by %d of 8 enemies" % [rate, random_seed, _bench.starts.size(), who.size()])
		assert_gte(who.size(), 4, "not always the same two")


## Whatever ends an attack gives the token back: a launch, a death, leaving the arena.
func test_tokens_come_back(way: String = use_parameters(["launch", "death", "leaving"])) -> void:
	if not needs([SHIELDBEARER]):
		return
	await crowd(1)
	for round_number: int in 2:
		assert_true(_bench.step_until(func() -> bool: return attackers() == 2, 1200), "round %d" % round_number)
		for enemy: CombatActor in _bench.director.context.opponents_of(_bench.player):
			if not enemy.runner.is_running():
				continue
			match way:
				"launch":
					enemy.call(&"change_state", &"launched")
				"death":
					enemy.call(&"die_in_place")
				"leaving":
					_bench.director.remove_actor(enemy)
		_bench.step(2)


func test_limit_follows_the_difficulty(limit: int = use_parameters([1, 3])) -> void:
	if not needs([SHIELDBEARER]):
		return
	await crowd(1)
	_bench.director.context.tokens.limit = limit
	var most: int = 0
	for _i: int in 1500:
		_bench.step()
		most = maxi(most, attackers())
	assert_eq(most, limit)
