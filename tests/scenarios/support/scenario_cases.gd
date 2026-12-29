extends GutTest
## The same recording gives the same events, with and without visuals. Subclasses choose the kit.
##
## tools/run_tests.ps1 splits the 100 runs over several processes with GODSEVER_SHARD=<number>/<of>. Every process
## makes its own recording, prints its hash, and the runner compares them; so it is also the same between processes.

const TOTAL_RUNS: int = 100
const SEEDS: int = 10
const SHARD_VARIABLE := "GODSEVER_SHARD"

var scenario: FightScenario
var expected: PackedStringArray


func kit() -> CombatKit:
	return CombatKit.game()


func make_scenario() -> FightScenario:
	return FightScenario.new(self, kit())


## The runner compares the processes for every fight.
func fight_name() -> String:
	return "duel"


func runs() -> int:
	var parts: PackedStringArray = OS.get_environment(SHARD_VARIABLE).split("/")
	return ceili(float(TOTAL_RUNS) / parts[1].to_int()) if parts.size() == 2 else TOTAL_RUNS


## The recording is the same for all tests, so it is made only once.
func before_all() -> void:
	scenario = make_scenario()
	for player_seed: int in range(1, SEEDS + 1):
		expected = await scenario.record(player_seed)
		if not scenario.kit.problems.is_empty() or scenario.is_good(expected):
			return
	expected = []
	scenario.kit.problems.append("no seed from 1 to %d gives a fight with enough contacts" % SEEDS)


## False and a failure if there is no recording to compare with.
func has_recording() -> bool:
	if expected.is_empty():
		fail_test("no recording: " + ", ".join(scenario.kit.problems))
		return false
	return true


func expect_same(actual: PackedStringArray, what: String) -> void:
	assert_eq(FightScenario.hash_of(actual), FightScenario.hash_of(expected),
		"%s: %s" % [what, FightScenario.difference(expected, actual)])


func test_every_replay_gives_the_same_events() -> void:
	if not has_recording():
		return
	var same: int = 0
	for run: int in runs():
		var actual: PackedStringArray = await scenario.replay()
		if actual == expected:
			same += 1
		else:
			fail_test("run %d, %s" % [run + 1, FightScenario.difference(expected, actual)])
			break
	assert_eq(same, runs(), "identical runs")
	report(same)


func report(same: int) -> void:
	print("SCENARIO EVENTS runs=%d events=%d hash=%s fight=%s" % [
		same, expected.size(), FightScenario.hash_of(expected), fight_name()])


func test_engine_ticks_give_the_same_events() -> void:
	if has_recording():
		expect_same(await scenario.replay_by_engine(), "one tick per frame")


func test_fight_without_visuals() -> void:
	if not has_recording():
		return
	var removed: Array[int] = []
	var remove: Callable = func(bench: CombatBench) -> void: removed.append(FightScenario.remove_visuals(bench))
	expect_same(await scenario.replay(remove), "visuals removed before the fight")
	expect_same(await scenario.replay(Callable(), remove), "visuals removed during the fight")
	for count: int in removed:
		assert_gte(count, 2, "player and enemy have a Visual that can be removed")
