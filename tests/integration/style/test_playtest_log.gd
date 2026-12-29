extends "res://tests/integration/style/style_test_case.gd"

const L: Array[StringName] = [&"gs_l1", &"gs_l2", &"gs_l3", &"gs_l4"]

var style: Defiance
var record: PlaytestLog
var book: ComboBook
var _folder: String = ""


func before_each() -> void:
	super()
	_folder = "user://test_playtest_%d" % OS.get_process_id()
	style = Defiance.new(CONFIG)
	style.bind(director.context, player)
	record = PlaytestLog.new(_folder)
	record.bind(director.context, player, style)
	book = record.book


func after_each() -> void:
	if not DirAccess.dir_exists_absolute(_folder):
		return
	for file: String in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)


## Plays an attack to its end. `connects` false = it swings through the air.
func _play(id: StringName, connects: bool = true, until: float = 24.0) -> void:
	start(player, attack(id))
	while player.runner.elapsed < until:
		player.runner.advance(1.0)
		record.tick(1.0)
		if connects and player.runner.elapsed == 11.0:
			contact(player, enemy)


func _play_all(ids: Array[StringName]) -> void:
	for id: StringName in ids:
		_play(id)


func _wait(frames: int = 60) -> void:
	player.runner.interrupt()
	for frame: int in frames:
		record.tick(1.0)


func test_mashing_one_string_is_one_combo() -> void:
	for time: int in 5:
		_play_all(L)
	_wait()
	assert_eq(book.found.keys(), ["gs_l1 gs_l2 gs_l3 gs_l4"])
	assert_eq(book.found["gs_l1 gs_l2 gs_l3 gs_l4"], 5)


func test_a_part_of_a_string_is_not_another_combo() -> void:
	for order: Array in [[3, 4], [4, 3]]:
		for length: int in order:
			_play_all(L.slice(0, length))
			_wait()
		assert_eq(book.different(), 1, str(order))


func test_different_openers_and_ends_are_different() -> void:
	_play_all(L)
	_wait()
	_play_all([&"gs_dl", &"gs_l1", &"gs_l2"] as Array[StringName])
	_wait()
	_play_all([&"gs_l1", &"gs_l2", &"gs_h"] as Array[StringName])
	_wait()
	_play_all([&"gs_bh", &"gs_al1", &"gs_al2", &"gs_al3"] as Array[StringName])
	_wait()
	assert_eq(book.different(), 4)


func test_two_actions_or_a_long_pause_are_no_combo() -> void:
	_play_all(L.slice(0, 2))
	_wait()
	_play(&"gs_l3")
	_play(&"gs_l4")
	_wait()
	assert_eq(book.different(), 0)


func test_a_miss_ends_the_combo_until_a_new_string() -> void:
	_play(&"gs_l1", false)
	_play_all(L.slice(1))
	assert_eq(book.different(), 0)
	_play_all(L)
	_wait()
	assert_eq(book.found.keys(), ["gs_l1 gs_l2 gs_l3 gs_l4"])


func test_a_startup_that_was_given_up_is_no_miss() -> void:
	_play(&"gs_l1")
	_play(&"gs_l2")
	_play(&"gs_h", false, 9.0)
	_play(&"gs_hc")
	_wait()
	assert_eq(book.found.keys(), ["gs_l1 gs_l2 gs_hc"])


func test_defence_is_part_of_a_combo() -> void:
	threaten(O.PERFECT_PARRY)
	_play(&"gs_h")
	director.context.severed.emit(player, enemy)
	_wait()
	assert_eq(book.found.keys(), ["perfect_parry gs_h sever"])


func test_the_file_holds_the_summary_and_nothing_personal() -> void:
	_play_all(L)
	record.finish()
	var text: String = FileAccess.get_file_as_string(record.file_path)
	var data: Dictionary = JSON.parse_string(text)
	assert_eq(int(data["different_combos"]), 1)
	assert_eq((data["combos"] as Array)[0]["actions"], ["gs_l1", "gs_l2", "gs_l3", "gs_l4"])
	assert_eq(data.keys(), ["actions", "best_rank", "combos", "different_combos", "minutes"])
	assert_false(text.contains(OS.get_environment("USERNAME")) and OS.get_environment("USERNAME") != "")


func test_automated_runs_write_nothing() -> void:
	assert_false(PlaytestLog.is_wanted(), "no window, no flag")
