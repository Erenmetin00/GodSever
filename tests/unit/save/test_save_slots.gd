extends "res://tests/unit/save/save_test_case.gd"

const DEFIANCE: DefianceConfig = preload("res://data/combat/style/defiance_config.tres")
const STORED: String = "res://tests/unit/save/files/"

var slots: SaveSlots


func before_each() -> void:
	super()
	slots = SaveSlots.new(folder)


func _progress() -> ProgressData:
	var data := ProgressData.new()
	data.complete_encounter(&"muster_gate")
	data.complete_encounter(&"shield_line")
	data.complete_encounter(&"muster_gate")
	data.note_rank(3, DEFIANCE)
	return data


func test_progress_survives() -> void:
	assert_eq(slots.save_progress(0, _progress()), OK)
	var loaded: ProgressData = SaveSlots.new(folder).load_progress(0)
	assert_eq(loaded.completed_encounters, [&"muster_gate", &"shield_line"] as Array[StringName])
	assert_true(loaded.has_completed(&"shield_line"))
	assert_eq(loaded.best_rank, &"unchained")


func test_only_a_better_rank_is_noted() -> void:
	var data := ProgressData.new()
	assert_true(data.note_rank(0, DEFIANCE))
	assert_true(data.note_rank(2, DEFIANCE))
	assert_false(data.note_rank(2, DEFIANCE))
	assert_false(data.note_rank(1, DEFIANCE))
	assert_eq(data.best_rank, &"defiant")


func test_three_separate_slots() -> void:
	for slot: int in SaveSlots.COUNT:
		var data := ProgressData.new()
		data.complete_encounter(StringName("e%d" % slot))
		assert_eq(slots.save_progress(slot, data), OK)
	assert_eq(slots.delete_slot(1), OK)
	assert_eq(slots.load_progress(0).completed_encounters, [&"e0"] as Array[StringName])
	assert_eq(slots.read_slot(1).status, S.MISSING)
	assert_eq(slots.load_progress(2).completed_encounters, [&"e2"] as Array[StringName])
	for wrong: int in [-1, 3]:
		assert_eq(slots.save_progress(wrong, _progress()), ERR_INVALID_PARAMETER)
		assert_eq(slots.read_slot(wrong).status, S.MISSING)


func test_settings_survive_and_are_separate() -> void:
	assert_eq(slots.load_settings().to_content(), SettingsData.new().to_content(), "defaults without a file")
	var data := SettingsData.new()
	data.hitstop = 0.5
	data.camera_shake = 0.0
	data.rumble = 0.25
	data.lock_after_kill = false
	data.game_speed = 0.8
	assert_eq(slots.save_settings(data), OK)
	slots.delete_slot(0)
	assert_eq(slots.load_settings().to_content(), data.to_content())


func test_settings_reach_the_feedback() -> void:
	var data := SettingsData.new()
	data.hitstop = 0.1
	data.camera_shake = 0.2
	data.rumble = 0.3
	data.flashes = 0.4
	data.sound = 0.5
	var feedback := FeedbackSettings.new()
	data.apply_to(feedback)
	assert_eq([feedback.hitstop, feedback.camera_motion, feedback.rumble, feedback.flashes, feedback.sound], [0.1, 0.2, 0.3, 0.4, 0.5])


func test_values_that_make_no_sense_are_corrected() -> void:
	var settings: SettingsData = SettingsData.from_content({
		"hitstop": 7.0, "camera_shake": -1.0, "rumble": "much", "lock_after_kill": 1.0, "game_speed": 0.1})
	assert_eq([settings.hitstop, settings.camera_shake, settings.rumble, settings.game_speed], [1.0, 0.0, 1.0, 0.7])
	assert_true(settings.lock_after_kill)
	var progress: ProgressData = ProgressData.from_content({"completed_encounters": ["a", 3.0, null, "a"], "best_rank": 4.0})
	assert_eq(progress.completed_encounters, [&"a"] as Array[StringName])
	assert_eq(progress.best_rank, &"")
	assert_eq(ProgressData.from_content({"completed_encounters": "a"}).completed_encounters.size(), 0)


## The files were written by version 1 and must stay readable for ever. Never write them again.
func test_stored_files_of_version_1() -> void:
	for name: String in ["slot_1", "settings"]:
		put(folder.path_join(name + ".json"), text_of(STORED + name + "_v1.json"))
	assert_eq(slots.read_slot(0).version, 1)
	assert_eq(slots.load_progress(0).to_content(), _progress().to_content())
	var settings: SettingsData = slots.load_settings()
	assert_eq([settings.hitstop, settings.lock_after_kill, settings.game_speed], [0.5, false, 0.8])


## No migration exists yet, so the chain is proven with two made-up steps on the stored file.
func test_migrations_run_in_order_from_the_stored_version() -> void:
	var steps: Array[Callable] = [
		func(content: Dictionary) -> Dictionary:
			var next: Dictionary = content.duplicate()
			next["encounters"] = next["completed_encounters"]
			next.erase("completed_encounters")
			return next,
		func(content: Dictionary) -> Dictionary:
			return content.merged({"count": (content["encounters"] as Array).size()}),
	]
	put(folder.path_join("slot_1.json"), text_of(STORED + "slot_1_v1.json"))
	var newer := SaveStore.new(folder, steps)
	var reading: SaveReading = newer.read("slot_1")
	assert_eq([reading.version, newer.newest_version()], [1, 3])
	assert_eq(reading.content, {"best_rank": "unchained", "encounters": ["muster_gate", "shield_line"], "count": 2})
	assert_eq(newer.write("slot_1", reading.content), OK)
	assert_eq(newer.read("slot_1").version, 3)
	assert_eq(int(newer.read("slot_1").content["count"] as float), 2, "not migrated twice")
	assert_eq(slots.read_slot(0).status, S.NEWER_VERSION)


func test_every_migration_has_its_stored_file() -> void:
	for version: int in range(1, SaveSlots.progress_migrations().size() + 2):
		assert_true(FileAccess.file_exists(STORED + "slot_1_v%d.json" % version), str(version))
	for version: int in range(1, SaveSlots.settings_migrations().size() + 2):
		assert_true(FileAccess.file_exists(STORED + "settings_v%d.json" % version), str(version))
