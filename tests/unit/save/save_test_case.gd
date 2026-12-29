extends GutTest
## Every test gets an own folder. Several copies of the game share user://, so the process number is part of it.

const FIRST: Dictionary = {"value": 1, "name": "first"}
const SECOND: Dictionary = {"value": 2, "name": "second"}

const S := SaveFormat.Status

var folder: String = ""
var store: SaveStore


func before_each() -> void:
	folder = "user://test_saves_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	store = SaveStore.new(folder)


func after_each() -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for file: String in DirAccess.get_files_at(folder):
		FileAccess.set_read_only_attribute(folder.path_join(file), false)
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


func put(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func text_of(path: String) -> String:
	return FileAccess.get_file_as_string(path)


## A save and its backup.
func write_two() -> void:
	assert_eq(store.write("slot", FIRST), OK)
	assert_eq(store.write("slot", SECOND), OK)


func value_of(reading: SaveReading) -> int:
	return int(reading.content.get("value", 0) as float)
