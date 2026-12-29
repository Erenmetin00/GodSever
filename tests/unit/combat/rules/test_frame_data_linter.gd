extends GutTest
## Runs the linter on files in a temporary folder: finding, loading and the rules between several files.

var folder: DirAccess
var root: String
var document: String


func before_each() -> void:
	document = FileAccess.get_file_as_string(WeaponTableRules.DOCUMENT)
	folder = DirAccess.create_temp("godsever_lint")
	root = folder.get_current_dir()
	folder.make_dir_recursive("weapons/greatsword")
	folder.make_dir_recursive("enemies/levy")


func after_each() -> void:
	# The folder removes itself with its last reference, but only when it is empty.
	_remove_contents(root)
	folder = null


func _remove_contents(path: String) -> void:
	for file: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	for child: String in DirAccess.get_directories_at(path):
		_remove_contents(path.path_join(child))
		DirAccess.remove_absolute(path.path_join(child))


func _save(action: ActionData, subfolder: String, file: String = "") -> void:
	var file_name: String = file if file != "" else "attack_%s.tres" % action.id
	var path: String = root.path_join(subfolder).path_join(file_name)
	assert_eq(ResourceSaver.save(action, path), OK, path)
	action.take_over_path(path)


func _save_weapon(actions: Array[ActionData]) -> void:
	var weapon := WeaponData.new()
	weapon.id = &"greatsword"
	for action: ActionData in actions:
		weapon.actions[StringName(action.id.trim_prefix("gs_"))] = action
	assert_eq(ResourceSaver.save(weapon, root.path_join("weapons/greatsword/weapon_greatsword.tres")), OK)


func _save_string(string: Array[ActionData]) -> void:
	for action: ActionData in string:
		_save(action, "weapons/greatsword")
	_save_weapon(string)


func _lint() -> FrameDataLinter:
	var linter := FrameDataLinter.new()
	linter.run(root, document)
	return linter


func _assert_only_error(part: String) -> void:
	var errors: Array[String] = _lint().errors
	assert_eq(errors.size(), 1, str(errors))
	assert_string_contains(str(errors), part)


func test_correct_data_pass() -> void:
	_save_string(LintSamples.string())
	_save(LintSamples.enemy(), "enemies/levy")
	var linter: FrameDataLinter = _lint()
	assert_eq(linter.errors, [] as Array[String])
	assert_eq(linter.warnings, [] as Array[String])
	assert_eq([linter.actions.size(), linter.weapons.size()], [5, 1])


func test_no_actions_is_an_error() -> void:
	_assert_only_error("no actions found")


func test_missing_table_is_an_error() -> void:
	_save(LintSamples.enemy(), "enemies/levy")
	document = "nothing"
	_assert_only_error("no weapon table found")


func test_single_action_rules_reach_the_files() -> void:
	var action: ActionData = LintSamples.enemy()
	action.path.length_m = 0.0
	_save(action, "enemies/levy")
	_assert_only_error("attack_levy_swing.tres:1: path has no striking part")


func test_wrong_file_name() -> void:
	_save(LintSamples.enemy(), "enemies/levy", "attack_other.tres")
	_assert_only_error("attack_levy_swing.tres")


func test_duplicate_id() -> void:
	folder.make_dir("enemies/other")
	_save(LintSamples.enemy(), "enemies/levy")
	_save(LintSamples.enemy(), "enemies/other")
	_assert_only_error("already used by")


func test_fairness_only_for_enemies() -> void:
	var action: ActionData = LintSamples.enemy()
	action.startup_frames = 20
	action.hits[0].first_frame = 21
	action.hits[0].last_frame = 24
	_save(action, "enemies/levy")
	_assert_only_error("telegraphs for 20")


func test_weapon_table_only_for_weapons() -> void:
	var string: Array[ActionData] = LintSamples.string()
	string[0].hits[0].power = 43.0
	_save_string(string)
	_assert_only_error("Pow is 43")


func test_string_dps_reaches_the_files() -> void:
	var string: Array[ActionData] = LintSamples.string()
	string[3].hits[0].power = 300.0
	_save_string(string)
	assert_string_contains(str(_lint().errors), "attack_gs_l1.tres:1: string DPS")


func test_followup_outside_the_weapon() -> void:
	var string: Array[ActionData] = LintSamples.string()
	string[3].followups = {&"light": &"gs_l5"}
	_save_string(string)
	_assert_only_error("gs_l4 continues with gs_l5")


func test_followup_in_the_folder_but_not_in_the_weapon() -> void:
	var string: Array[ActionData] = LintSamples.string()
	for action: ActionData in string:
		_save(action, "weapons/greatsword")
	_save_weapon(string.slice(0, 3))
	_assert_only_error("gs_l3 continues with gs_l4")


func test_followup_of_an_enemy() -> void:
	var action: ActionData = LintSamples.enemy()
	action.followups = {&"next": &"levy_swing_2"}
	_save(action, "enemies/levy")
	_assert_only_error("levy_swing continues with levy_swing_2")


func test_pause_followup_outside_the_weapon() -> void:
	var string: Array[ActionData] = LintSamples.string()
	string[1].pause_followup = &"gs_pl"
	string[1].pause_first_frame = 14
	string[1].pause_last_frame = 30
	_save_string(string)
	_assert_only_error("gs_l2 continues with gs_pl")


func test_field_rules_reach_the_files() -> void:
	var action: ActionData = LintSamples.enemy()
	action.absorb_damage_share = 0.5
	_save(action, "enemies/levy")
	_assert_only_error("absorb frames 0-0")


func test_juggle_weight_only_for_weapons() -> void:
	var enemy: ActionData = LintSamples.enemy()
	enemy.hits[0].juggle_weight = 12.0
	_save(enemy, "enemies/levy")
	var string: Array[ActionData] = LintSamples.string()
	string[0].hits[0].juggle_weight = 12.0
	_save_string(string)
	_assert_only_error("attack_gs_l1.tres:1: hit 0: juggle weight 12")


func test_sequence_of_an_enemy() -> void:
	var first: ActionData = LintSamples.enemy()
	first.cancel_frame = 29
	first.hits[0].power = 350.0
	first.hits[0].reaction = HitData.Reaction.KNOCKDOWN
	first.followups = {&"next": &"levy_second"}
	_save(first, "enemies/levy")
	var second: ActionData = LintSamples.enemy()
	second.id = &"levy_second"
	second.hits[0].power = 350.0
	second.cancel_frame = 29
	second.hits[0].reaction = HitData.Reaction.KNOCKDOWN
	second.followups = {&"next": &"levy_third"}
	_save(second, "enemies/levy")
	var third: ActionData = LintSamples.enemy()
	third.id = &"levy_third"
	third.hits[0].power = 0.0
	_save(third, "enemies/levy")
	assert_eq(_lint().errors, [] as Array[String], "700 is allowed")
	third.hits[0].power = 1.0
	_save(third, "enemies/levy")
	_assert_only_error("attack_levy_swing.tres:1: levy_swing > levy_second > levy_third")


func test_action_built_into_the_weapon_file() -> void:
	_save(LintSamples.enemy(), "enemies/levy")
	_save_weapon([LintSamples.light()])
	_assert_only_error("does not point to a file of its own")


func test_empty_slot() -> void:
	_save(LintSamples.enemy(), "enemies/levy")
	var weapon := WeaponData.new()
	weapon.actions[&"l1"] = null
	assert_eq(ResourceSaver.save(weapon, root.path_join("weapons/weapon_empty.tres")), OK)
	_assert_only_error("slot l1 is empty")


func test_action_without_hits_is_a_warning() -> void:
	var action: ActionData = LintSamples.enemy()
	action.hits = []
	_save(action, "enemies/levy")
	var linter: FrameDataLinter = _lint()
	assert_eq(linter.errors, [] as Array[String])
	assert_eq(linter.warnings.size(), 1)


func test_attack_file_of_another_type() -> void:
	_save(LintSamples.enemy(), "enemies/levy")
	assert_eq(ResourceSaver.save(HitData.new(), root.path_join("enemies/attack_nothing.tres")), OK)
	_assert_only_error("is not an ActionData")
