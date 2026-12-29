extends GutTest
## Phase 3 acceptance, "no infinite combo found by the simulator", against every regular enemy, in the open and in front
## of a wall. A quick search here; `pwsh tools/search_juggles.ps1` looks much further.

const DEPTH_VARIABLE := "GODSEVER_JUGGLES"
const WEIGHT := "res://src/combat/defence/juggle_weight.gd"
const GOALS := JuggleSearch.Goal
## [enemy, in front of a wall, goal].
const CASES: Array[Array] = [
	["levy", false, GOALS.JUGGLE], ["levy", true, GOALS.JUGGLE], ["lancer", false, GOALS.JUGGLE],
	["shieldbearer", false, GOALS.JUGGLE], ["lancer", true, GOALS.JUGGLE], ["shieldbearer", true, GOALS.JUGGLE],
	["levy", false, GOALS.GROUND_STRING], ["levy", false, GOALS.LOCK],
]
## A way through poise and guard value (Boss Bible 12), in the letters of JuggleLab.
const OPENINGS: Dictionary[String, String] = {"levy": "B", "lancer": "BB", "shieldbearer": "1HB"}

var _is_deep: bool = OS.get_environment(DEPTH_VARIABLE) == "deep"
var _checked: int = 0
var _waiting: int = 0


func after_all() -> void:
	print("COVERAGE juggles checked=%d waiting=%d of=%d" % [_checked, _waiting, CASES.size()])


func test_combos(case: Array = use_parameters(TestParts.mine(CASES))) -> void:
	var is_judged: bool = case[2] == GOALS.JUGGLE
	var what: String = "%s%s, %s" % [case[0], " at a wall" if case[1] else "", GOALS.find_key(case[2]).to_lower()]
	if is_judged and not ResourceLoader.exists(WEIGHT):
		_wait(what + ": juggle weight does not exist yet (enemies)")
		return
	if not ResourceLoader.exists(CombatKit.ENEMIES % case[0]):
		_wait(what + ": the enemy does not exist yet (enemies)")
		return
	var lab := JuggleLab.new(self, CombatKit.game())
	lab.enemy_name = case[0]
	lab.has_wall = case[1]
	if not await lab.open():
		fail_test("%s: %s" % [what, lab.finish()])
		return
	var search := JuggleSearch.new(lab)
	search.goal = case[2]
	search.opening = OPENINGS[case[0]] if is_judged else ""
	search.width = 400 if _is_deep else 6
	search.run()
	_checked += 1
	print("JUGGLES %s: moves=%s %s" % [what, "".join(lab.moves), search.summary()])
	if not is_judged:
		# I-27 allows both. The number is reported, not judged.
		assert_gt(search.longest_hits, 0, "a string hits")
	else:
		assert_eq(search.endless_line, "", what + ": endless juggle, see JuggleLab for the letters")
		assert_gt(search.longest_hits, 2, what + ": the search did juggle it")
		assert_true(search.is_closed, what + ": every line that was followed ends with a standing enemy")
	assert_eq(lab.finish(), [] as Array[String])


func _wait(why: String) -> void:
	_waiting += 1
	pending(why)
