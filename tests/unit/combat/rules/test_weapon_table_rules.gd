extends GutTest

var table: Dictionary[StringName, Dictionary]


func before_all() -> void:
	table = WeaponTableRules.parse(FileAccess.get_file_as_string(WeaponTableRules.DOCUMENT))


## Actions as the table describes them, with one hit each.
func _from_table(ids: Array) -> Dictionary[StringName, ActionData]:
	var result: Dictionary[StringName, ActionData] = {}
	for id: StringName in ids:
		var row: Dictionary = table[id]
		result[id] = LintSamples.action(id, [int(row.S), int(row.A), int(row.R)], int(row.C), row.Pow, row.Stg)
		result[id].commitment = ActionData.Commitment.get(row.Tag)
	return result


func test_reads_the_whole_document() -> void:
	assert_eq(table.size(), 98, "committed scope, Weapon Design Bible 1")
	assert_eq(table[&"gs_l1"], {S = 12.0, A = 4.0, R = 22.0, C = 22.0, Pow = 44.0, Stg = 8.0, Tag = "FREE"})
	assert_eq(table[&"gs_l4"].C, -1)
	assert_eq(WeaponTableRules.parse("no table here").size(), 0)


func test_every_row_agrees_with_itself() -> void:
	var actions: Dictionary[StringName, ActionData] = _from_table(table.keys())
	for id: StringName in actions:
		assert_eq(WeaponTableRules.check(actions[id], table), [] as Array[String], id)


func test_every_column_is_compared() -> void:
	var changes: Dictionary[String, Callable] = {
		"S is 13": func(a: ActionData) -> void: a.startup_frames = 13,
		"A is 5": func(a: ActionData) -> void: a.active_frames = 5,
		"R is 21": func(a: ActionData) -> void: a.recovery_frames = 21,
		"C is -1": func(a: ActionData) -> void: a.cancel_frame = -1,
		"Pow is 45": func(a: ActionData) -> void: a.hits[0].power = 45.0,
		"Stg is 9": func(a: ActionData) -> void: a.hits[0].stagger = 9.0,
		"Tag is FIRM": func(a: ActionData) -> void: a.commitment = ActionData.Commitment.FIRM,
	}
	for message: String in changes:
		var action: ActionData = LintSamples.light()
		changes[message].call(action)
		var findings: Array[String] = WeaponTableRules.check(action, table)
		assert_eq(findings.size(), 1, message)
		assert_string_contains(str(findings), message)


func test_unknown_action_and_unreadable_cell() -> void:
	var action: ActionData = LintSamples.light()
	action.id = &"gs_l9"
	assert_string_contains(str(WeaponTableRules.check(action, table)), "not in the Weapon Design Bible")
	var damaged: Dictionary[StringName, Dictionary] = WeaponTableRules.parse(
			"| GS-L1 | Oath Cut | 12 | 4 | ? | 22 | 44 | 8 | FREE | |")
	assert_eq(WeaponTableRules.check(LintSamples.light(), damaged).size(), 1)


func test_power_is_summed_over_groups_not_windows() -> void:
	var action: ActionData = LintSamples.light()
	var same_group: HitData = LintSamples.hit(15, 16, 40.0, 2.0)
	var next_group: HitData = LintSamples.hit(15, 16, 10.0, 3.0)
	next_group.group = 1
	action.hits.append_array([same_group, next_group])
	assert_eq(WeaponTableRules.total_of(action, &"power"), 54.0)
	assert_eq(WeaponTableRules.total_of(action, &"stagger"), 11.0)


## Weapon Design Bible 1.2 lists these results.
func test_string_dps_matches_the_document() -> void:
	var strings: Dictionary[String, Array] = WeaponTableRules.complete_strings(_from_table(table.keys()), table)
	var expected: Dictionary[String, int] = {"gs": 122, "tb": 114, "sc": 111, "ga": 117, "cb": 104, "sp": 119}
	assert_eq(strings.size(), expected.size())
	for weapon: String in expected:
		assert_eq(roundi(WeaponTableRules.string_dps(strings[weapon])), expected[weapon], weapon)
		assert_eq(WeaponTableRules.check_string(strings[weapon]).size(), 0, weapon)


func test_string_dps_outside_the_band() -> void:
	for power: float in [10.0, 200.0]:
		var string: Array[ActionData] = LintSamples.string()
		string[3].hits[0].power = power
		assert_string_contains(str(WeaponTableRules.check_string(string)), "string DPS")


func test_unfinished_strings_are_not_judged() -> void:
	assert_eq(WeaponTableRules.complete_strings(
			_from_table([&"gs_l1", &"gs_l2", &"gs_l3"]), table).size(), 0)
	assert_eq(WeaponTableRules.complete_strings(
			_from_table([&"tb_l1", &"tb_l2", &"tb_l3", &"tb_l4"]), table).size(), 0, "the fifth light is missing")
