extends "res://tests/scenarios/support/scenario_cases.gd"
## Phase 3: a mixed encounter of three waves is the same in 100 of 100 runs, with and without visuals.


func make_scenario() -> FightScenario:
	return MixedScenario.new(self, kit())


func fight_name() -> String:
	return "mixed"


## At the start nobody but Kael is there, so the visuals of the enemies can only be removed in the middle.
func test_fight_without_visuals() -> void:
	if not has_recording():
		return
	var removed: Array[int] = []
	var remove: Callable = func(bench: CombatBench) -> void: removed.append(FightScenario.remove_visuals(bench))
	expect_same(await scenario.replay(Callable(), remove), "visuals removed during the fight")
	assert_gte(removed[0], 2, "Kael and at least one enemy")
