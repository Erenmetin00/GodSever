extends "res://tests/acceptance/support/phase_3/phase_3_case.gd"
## Combat Design 10 and I-33. The numbers stand here again, so that a changed file is noticed.

const CONFIG := "res://data/combat/style/defiance_config.tres"
## Rank -> points, decay per second, Ichor gain.
const RANKS: Array[Array] = [
	[&"bound", 0.0, 0.0, 1.0], [&"restless", 150.0, 10.0, 1.1], [&"defiant", 350.0, 15.0, 1.2],
	[&"unchained", 600.0, 20.0, 1.3], [&"heretic", 900.0, 28.0, 1.4], [&"godsever", 1300.0, 36.0, 1.5],
]
const NEUTRAL := BufferedInput.Direction.NEUTRAL
## Slot -> points of the action when it is fresh, input, direction.
const ACTIONS: Dictionary[String, Array] = {
	"l1": [10.0, InputActions.LIGHT, NEUTRAL], "h": [20.0, InputActions.HEAVY, NEUTRAL],
	"bh": [25.0, InputActions.HEAVY, BufferedInput.Direction.BACK], "wa": [30.0, InputActions.WEAPON_ART, NEUTRAL],
}

var _bench: CombatBench
var _style: RefCounted
var _rewards: Array[Array] = []


func fight(distance: float = 1.5) -> bool:
	if not needs([DEFIANCE, CONFIG, WEAPON_FOLDER % "wa"]):
		return false
	_bench = await duel(distance)
	_bench.make_durable(probe())
	_style = (load(DEFIANCE) as GDScript).new(load(CONFIG))
	_style.call(&"bind", _bench.director.context, _bench.player)
	_rewards.clear()
	_style.connect(&"rewarded", func(id: StringName, gain: float, freshness: float) -> void:
		_rewards.append([id, gain, freshness]))
	return true


func probe() -> ProbeActor:
	return actor(_bench, "probe") as ProbeActor


func points() -> float:
	return _style.get(&"points")


## Straight to a number of points; how they were earned does not matter for what follows.
func set_points(value: float) -> void:
	_style.call(&"_set_points", value)


func pass_time(frames: float) -> void:
	for _i: int in ticks(frames):
		_style.call(&"tick", CombatClock.frames_per_tick())


func perform(slot: String) -> void:
	# Knockback would soon carry the target out of reach.
	probe().global_position = _bench.player.global_position - _bench.player.global_basis.z * 1.5
	_bench.step(2)
	_bench.source.tap(ACTIONS[slot][1] as StringName, ACTIONS[slot][2] as BufferedInput.Direction)
	_bench.step(110)


func test_ranks() -> void:
	if not needs([DEFIANCE, CONFIG]):
		return
	var found: Array[Array] = []
	for rank: Resource in load(CONFIG).get(&"ranks"):
		found.append([rank.get(&"id"), rank.get(&"points"), rank.get(&"decay_per_second"), rank.get(&"ichor_mult")])
	assert_eq(found, RANKS)


func test_points_of_actions(slot: String = use_parameters(ACTIONS.keys())) -> void:
	if not await fight():
		return
	perform(slot)
	assert_eq(_rewards, [[StringName("gs_" + slot), ACTIONS[slot][0], 1.0]] as Array[Array])


func test_freshness() -> void:
	if not await fight():
		return
	for _i: int in 5:
		perform("l1")
	assert_eq(_rewards.map(func(reward: Array) -> float: return snappedf(reward[1] as float, 0.001)), [10.0, 6.0, 3.0, 1.0, 1.0])
	# Eight other successes push all of them out of the last eight.
	for _i: int in 4:
		perform("h")
		perform("bh")
	perform("l1")
	assert_eq(_rewards[-1], [&"gs_l1", 10.0, 1.0], "fresh again")


## An attack that hits nobody is worth nothing.
func test_no_points_for_a_miss() -> void:
	if not await fight(12.0):
		return
	_bench.source.tap(InputActions.LIGHT)
	_bench.step(60)
	assert_eq(_rewards.size(), 0)
	assert_eq(points(), 0.0)


func test_hits_cost_a_rank_and_guarding_nothing(row: Array = use_parameters([
		[700.0, false, 350.0], [350.0, false, 150.0], [160.0, false, 0.0], [700.0, true, 700.0]])) -> void:
	if not await fight():
		return
	set_points(row[0])
	if row[1]:
		_bench.source.hold(InputActions.GUARD)
		_bench.step(30)
	probe().attack(ProbeActor.blast(3))
	_bench.step(10)
	assert_eq(_bench.hits_on(PLAYER).size(), 1)
	assert_eq(points(), row[2] as float)


func test_perfect_answers() -> void:
	if not await fight():
		return
	_bench.source.hold(InputActions.GUARD)
	probe().attack(ProbeActor.blast(5))
	_bench.step(10)
	assert_eq(_bench.hits_on(PLAYER)[0].outcome, O.PERFECT_PARRY)
	assert_eq(points(), 50.0)
	_bench.source.release(InputActions.GUARD)
	_bench.step(80)
	_bench.source.tap(InputActions.DASH)
	probe().attack(ProbeActor.blast(4))
	_bench.step(10)
	assert_eq(_bench.hits_on(PLAYER)[-1].outcome, O.PERFECT_DODGE)
	assert_eq(points(), 90.0)


func test_decay_per_second_and_its_pause(rate: int = use_parameters(RATES)) -> void:
	await at_rate(rate)
	if not await fight(5.0):
		return
	for row: Array in RANKS.slice(1):
		set_points(0.0)
		set_points((row[1] as float) + 40.0)
		pass_time(60.0)
		assert_almost_eq(points(), (row[1] as float) + 40.0 - (row[2] as float), 0.01, "%s after one second" % row[0])
	var before: float = points()
	_bench.director.remove_actor(probe())
	pass_time(300.0)
	assert_eq(points(), before, "no enemy, no decay")


## "Never damage."
func test_the_highest_rank_hits_no_harder() -> void:
	if not await fight():
		return
	perform("l1")
	set_points(1400.0)
	perform("l1")
	var hits: Array[Dictionary] = _bench.hits_on(&"probe")
	assert_eq(hits.size(), 2)
	assert_eq(hits[0].damage, hits[1].damage)
