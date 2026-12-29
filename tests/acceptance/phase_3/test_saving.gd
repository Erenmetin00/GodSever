extends "res://tests/acceptance/support/phase_3/phase_3_case.gd"
## Technical Architecture 10: versioned, checksummed, written so that a crash never costs the last good save. Tests the
## files from outside, the way a broken disk or an impatient player would treat them.

const SLOTS := "res://src/core/save/save_slots.gd"
const PROGRESS := "res://src/core/save/progress_data.gd"
const FORMAT := "res://src/core/save/save_format.gd"
const FOLDER := "user://qa_saves"

var _slots: RefCounted


func before_each() -> void:
	_clear()
	if ResourceLoader.exists(SLOTS):
		_slots = (load(SLOTS) as GDScript).new(FOLDER)


func after_all() -> void:
	_clear()


func _clear() -> void:
	if not DirAccess.dir_exists_absolute(FOLDER):
		return
	for file: String in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)


func progress(encounters: Array = []) -> RefCounted:
	var data: RefCounted = (load(PROGRESS) as GDScript).new()
	for id: StringName in encounters:
		data.call(&"complete_encounter", id)
	return data


func save(slot: int, encounters: Array) -> void:
	assert_eq(_slots.call(&"save_progress", slot, progress(encounters)), OK)


func loaded(slot: int) -> Array:
	return Array(_slots.call(&"load_progress", slot).get(&"completed_encounters") as Array, TYPE_NIL, &"", null)


func path_of(slot: int) -> String:
	return FOLDER.path_join("slot_%d.json" % (slot + 1))


func overwrite(path: String, bytes: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func test_three_separate_slots() -> void:
	if not needs([SLOTS]):
		return
	var odd: StringName = &"ş, 漢 and \"quotes\""
	for slot: int in 3:
		assert_eq(loaded(slot), [], "empty at first")
		save(slot, [StringName("fight_%d" % slot), odd])
	for slot: int in 3:
		assert_eq(loaded(slot), [StringName("fight_%d" % slot), odd])
	assert_ne(_slots.call(&"save_progress", 3, progress()), OK, "there is no fourth slot")


## Cut off anywhere, the older save comes back and nothing else.
func test_cut_off_file_gives_the_save_before() -> void:
	if not needs([SLOTS]):
		return
	save(0, [&"first"])
	save(0, [&"first", &"second"])
	var whole: PackedByteArray = FileAccess.get_file_as_bytes(path_of(0))
	assert_eq(loaded(0), [&"first", &"second"])
	var wrong: Array[int] = []
	for length: int in whole.size():
		overwrite(path_of(0), whole.slice(0, length))
		if loaded(0) != [&"first"]:
			wrong.append(length)
	assert_gt(whole.size(), 50)
	assert_eq(wrong, [] as Array[int], "lengths at which something else was loaded")


## A changed byte is either noticed, or it changed nothing that matters (spaces).
func test_no_changed_byte_is_believed() -> void:
	if not needs([SLOTS]):
		return
	save(0, [&"first"])
	save(0, [&"first", &"second"])
	var whole: PackedByteArray = FileAccess.get_file_as_bytes(path_of(0))
	var believed: Array[int] = []
	for place: int in whole.size():
		for change: int in [1, 32, 128]:
			var bytes: PackedByteArray = whole.duplicate()
			bytes[place] = bytes[place] ^ change
			overwrite(path_of(0), bytes)
			if loaded(0) not in [[&"first"], [&"first", &"second"]]:
				believed.append(place)
	assert_eq(believed, [] as Array[int], "bytes whose change was taken for a save")


func test_damaged_twice_starts_empty_and_can_save_again() -> void:
	if not needs([SLOTS]):
		return
	save(0, [&"first"])
	save(0, [&"second"])
	for file: String in DirAccess.get_files_at(FOLDER):
		overwrite(FOLDER.path_join(file), "rubbish".to_utf8_buffer())
	assert_eq(loaded(0), [])
	save(0, [&"third"])
	assert_eq(loaded(0), [&"third"])


func test_save_of_a_newer_game_is_left_alone() -> void:
	if not needs([SLOTS]):
		return
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var text: String = (load(FORMAT) as GDScript).call(&"encode", {"anything": 1}, 99)
	overwrite(path_of(0), text.to_utf8_buffer())
	assert_eq(loaded(0), [])
	assert_ne(_slots.call(&"save_progress", 0, progress()), OK)
	assert_eq(FileAccess.get_file_as_bytes(path_of(0)), text.to_utf8_buffer())


## A crash between two steps of writing leaves a temporary file behind. It is neither loaded nor in the way.
func test_left_over_temporary_file() -> void:
	if not needs([SLOTS]):
		return
	save(0, [&"first"])
	overwrite(path_of(0) + ".tmp", "half a sa".to_utf8_buffer())
	assert_eq(loaded(0), [&"first"])
	save(0, [&"second"])
	assert_eq(loaded(0), [&"second"])
