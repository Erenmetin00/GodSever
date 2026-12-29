extends GutTest
## K-25: the bake script must not overwrite what was tuned by hand in the .tres files.

const Bake := preload("res://src/weapons/authoring/bake_greatsword.gd")
const FILE := "res://data/weapons/greatsword/attack_gs_h.tres"


func _tuned(change: Callable) -> Array[String]:
	var action: ActionData = (load(FILE) as ActionData).duplicate(true)
	var hit: HitData = action.hits[0].duplicate()
	action.hits = [hit]
	change.call(action)
	return ActionDiff.compare(action, load(FILE))


func test_nothing_is_written_without_naming_it() -> void:
	assert_eq(Bake.slots_to_write([]), [] as Array[StringName])
	assert_eq(Bake.slots_to_write(["--write="]), [] as Array[StringName])
	assert_eq(Bake.slots_to_write(["--other", "pl"]), [] as Array[StringName])
	assert_eq(Bake.slots_to_write(["--write=pl, hc"]), [&"pl", &"hc"] as Array[StringName])


func test_equal_actions_have_no_difference() -> void:
	assert_eq(_tuned(func(_a: ActionData) -> void: pass), [] as Array[String])


func test_every_kind_of_tuning_is_noticed() -> void:
	var cases: Dictionary[String, Callable] = {
		"startup_frames: file 21, source 20": func(a: ActionData) -> void: a.startup_frames = 21,
		"hits[0].knockback_m: file 1.5, source 1.4": func(a: ActionData) -> void: a.hits[0].knockback_m = 1.5,
		"hits: file has 0": func(a: ActionData) -> void: a.hits = [],
		"hits[0].feedback": func(a: ActionData) -> void: a.hits[0].feedback = null,
		"motion_keys: 1 of": func(a: ActionData) -> void: a.motion_keys[1] = Vector2(16, 0.2),
		"path.grips: 1 of": func(a: ActionData) -> void: a.path.grips[3] += Vector3(0, 0.001, 0),
		"followups": func(a: ActionData) -> void: a.followups = {&"light": &"gs_l1"},
	}
	for message: String in cases:
		var findings: Array[String] = _tuned(cases[message])
		assert_eq(findings.size(), 1, "%s in %s" % [message, findings])
		assert_string_contains(str(findings), message)


## Builds every action of the source, so a broken table is noticed before somebody bakes with it.
func test_the_source_builds_all_actions() -> void:
	for slot: StringName in GreatswordTable.ATTACKS:
		var findings: Array[String] = ActionRules.check(GreatswordTable.action(slot))
		assert_eq(findings, [] as Array[String], slot)
