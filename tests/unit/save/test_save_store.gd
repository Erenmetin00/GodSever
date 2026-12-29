extends "res://tests/unit/save/save_test_case.gd"


## A disk that is full after some characters.
class FullDisk extends SaveStore:
	var room_for: int = 0
	## A disk that claims success is worse than one that reports the error.
	var admits_it: bool = true

	func _write_text(path: String, text: String) -> Error:
		var error: Error = super(path, text.left(room_for))
		return ERR_FILE_CANT_WRITE if admits_it else error


## The power fails after a number of moves.
class PowerCut extends SaveStore:
	var moves_left: int = 0

	func _move(from: String, to: String) -> Error:
		moves_left -= 1
		return super(from, to) if moves_left >= 0 else ERR_CANT_RESOLVE

	func _remove(_path: String) -> Error:
		return OK


func test_write_and_read() -> void:
	assert_eq(store.write("slot", {"a": [1, 2.5, "x"], "b": {"c": true, "d": 0.1}, "ü": "Ğ 🗡 \"\\ \n"}), OK)
	var reading: SaveReading = store.read("slot")
	assert_true(reading.is_ok())
	assert_false(reading.is_backup)
	assert_eq(reading.version, 1)
	assert_eq(reading.content["a"], [1.0, 2.5, "x"])
	assert_eq(reading.content["b"], {"c": true, "d": 0.1})
	assert_eq(reading.content["ü"], "Ğ 🗡 \"\\ \n")


func test_the_file_is_json_with_version_and_checksum() -> void:
	store.write("slot", FIRST)
	var data: Dictionary = JSON.parse_string(text_of(store.path_of("slot")))
	assert_eq(data["schema_version"], 1.0)
	assert_eq((data["checksum"] as String).length(), 64)
	assert_eq((data["content"] as Dictionary)["name"], "first")


func test_the_old_save_becomes_the_backup_and_no_temporary_file_stays() -> void:
	write_two()
	assert_eq(DirAccess.get_files_at(folder), PackedStringArray(["slot.json", "slot.json.backup"]))
	assert_eq(value_of(store.read("slot")), 2)
	DirAccess.remove_absolute(store.path_of("slot"))
	var reading: SaveReading = store.read("slot")
	assert_eq([value_of(reading), reading.is_backup], [1, true])


func test_missing() -> void:
	var reading: SaveReading = store.read("slot")
	assert_eq(reading.status, S.MISSING)
	assert_true(reading.content.is_empty())


func test_every_damage_falls_back_to_the_backup() -> void:
	write_two()
	var good: String = text_of(store.path_of("slot"))
	var damaged: Dictionary[String, String] = {
		"empty": "", "no json": "hello", "a list": "[]", "changed value": good.replace("second", "Second"),
		"changed version": good.replace("\"schema_version\": 1", "\"schema_version\": 2"),
		"no version": good.replace("schema_version", "version"),
		"version is text": good.replace("\"schema_version\": 1", "\"schema_version\": \"1\""),
		"no checksum": good.replace("checksum", "sum"),
		"resource file": "[gd_resource type=\"Resource\" format=3]\n[resource]\n",
	}
	for kind: String in damaged:
		assert_ne(damaged[kind], good, kind)
		put(store.path_of("slot"), damaged[kind])
		var reading: SaveReading = store.read("slot")
		assert_eq([value_of(reading), reading.is_backup], [1, true], kind)


func test_every_truncation_is_noticed() -> void:
	write_two()
	var good: String = text_of(store.path_of("slot"))
	for length: int in good.length():
		assert_ne(SaveFormat.decode(good.left(length), 1)["status"], S.OK, str(length))


func test_every_flipped_byte_is_noticed_or_harmless() -> void:
	store.write("slot", FIRST)
	var good: PackedByteArray = FileAccess.get_file_as_bytes(store.path_of("slot"))
	var wrong: int = 0
	for place: int in good.size():
		for bit: int in 8:
			var bytes: PackedByteArray = good.duplicate()
			bytes[place] ^= 1 << bit
			var decoded: Dictionary = SaveFormat.decode_bytes(bytes, 1)
			if decoded["status"] == S.OK and decoded["content"] != store.read("slot").content:
				wrong += 1
	assert_eq(wrong, 0, "%d bytes, 8 bits each" % good.size())


func test_both_damaged() -> void:
	write_two()
	put(store.path_of("slot"), "x")
	put(store.path_of("slot") + SaveStore.BACKUP, "y")
	assert_eq(store.read("slot").status, S.DAMAGED)
	assert_eq(store.write("slot", FIRST), OK, "the slot can be used again")
	assert_eq(value_of(store.read("slot")), 1)


func test_a_damaged_save_never_replaces_the_good_backup() -> void:
	write_two()
	put(store.path_of("slot"), "x")
	assert_eq(store.write("slot", {"value": 3}), OK)
	assert_eq(value_of(store.read("slot")), 3)
	assert_eq(value_of(store._read_file(store.path_of("slot") + SaveStore.BACKUP)), 1)


func test_a_newer_version_is_reported_and_never_overwritten() -> void:
	var newer := SaveStore.new(folder, [func(content: Dictionary) -> Dictionary: return content] as Array[Callable])
	store.write("slot", FIRST)
	newer.write("slot", SECOND)
	var reading: SaveReading = store.read("slot")
	assert_eq([reading.status, reading.version, reading.is_backup], [S.NEWER_VERSION, 2, false])
	assert_true(reading.content.is_empty())
	assert_ne(store.write("slot", FIRST), OK)
	assert_eq(value_of(newer.read("slot")), 2)


func test_a_half_written_temporary_file_is_ignored() -> void:
	write_two()
	var good: String = text_of(store.path_of("slot"))
	put(store.path_of("slot") + SaveStore.TEMPORARY, good.left(40))
	assert_eq(value_of(store.read("slot")), 2)
	assert_eq(store.write("slot", {"value": 3}), OK)
	assert_eq(value_of(store.read("slot")), 3)
	assert_eq(DirAccess.get_files_at(folder).size(), 2)


func test_a_full_disk_keeps_the_last_save(admits: bool = use_parameters([true, false])) -> void:
	write_two()
	var disk := FullDisk.new(folder)
	disk.admits_it = admits
	for room: int in [0, 1, 60]:
		disk.room_for = room
		assert_ne(disk.write("slot", {"value": 3}), OK)
		assert_eq(value_of(store.read("slot")), 2)
		assert_false(store.read("slot").is_backup)
		assert_false(FileAccess.file_exists(store.path_of("slot") + SaveStore.TEMPORARY))


func test_an_interruption_at_any_point_leaves_a_save() -> void:
	for moves: int in 3:
		store.delete("slot")
		write_two()
		var cut := PowerCut.new(folder)
		cut.moves_left = moves
		cut.write("slot", {"value": 3})
		assert_eq(value_of(store.read("slot")), [2, 2, 3][moves], "after %d moves" % moves)
		assert_eq(store.write("slot", {"value": 4}), OK)
		assert_eq(value_of(store.read("slot")), 4)


func test_a_read_only_temporary_file_is_an_error_and_not_a_crash() -> void:
	write_two()
	var blocked: String = store.path_of("slot") + SaveStore.TEMPORARY
	put(blocked, "")
	assert_eq(FileAccess.set_read_only_attribute(blocked, true), OK)
	assert_ne(store.write("slot", {"value": 3}), OK)
	assert_eq(value_of(store.read("slot")), 2)


func test_a_folder_that_cannot_exist_is_an_error() -> void:
	put(folder.path_join("file"), "x")
	var impossible := SaveStore.new(folder.path_join("file"))
	assert_ne(impossible.write("slot", FIRST), OK)
	assert_eq(impossible.read("slot").status, S.MISSING)
	assert_push_error_count(0)


func test_delete() -> void:
	write_two()
	assert_eq(store.delete("slot"), OK)
	assert_eq(store.read("slot").status, S.MISSING)
	assert_eq(DirAccess.get_files_at(folder).size(), 0)
	assert_eq(store.delete("slot"), OK, "nothing to delete is fine")
