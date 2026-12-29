class_name SaveStore extends RefCounted
## Keeps one kind of save as files (Technical Architecture 10). At every moment at least one complete file is on
## the disk: the new text goes into a temporary file and is read back, the old save becomes the backup, and only
## then the temporary file gets the final name.

const EXTENSION: String = ".json"
const BACKUP: String = ".backup"
const TEMPORARY: String = ".tmp"

var folder: String

## migrations[0] turns the content of version 1 into version 2 and so on: Callable(Dictionary) -> Dictionary.
var _migrations: Array[Callable]


func _init(save_folder: String, migrations: Array[Callable] = []) -> void:
	folder = save_folder
	_migrations = migrations


func newest_version() -> int:
	return _migrations.size() + 1


func path_of(name: String) -> String:
	return folder.path_join(name + EXTENSION)


## The save, or its backup if the save is missing or damaged. A save of a newer game is reported and left alone.
func read(name: String) -> SaveReading:
	var path: String = path_of(name)
	var reading: SaveReading = _read_file(path)
	if reading.status in [SaveFormat.Status.OK, SaveFormat.Status.NEWER_VERSION]:
		return reading
	var older: SaveReading = _read_file(path + BACKUP)
	if older.status == SaveFormat.Status.OK:
		older.is_backup = true
		return older
	# A damaged save tells more than a missing backup.
	return reading if reading.status == SaveFormat.Status.DAMAGED else older


## Whatever goes wrong, the last good save stays readable.
func write(name: String, content: Dictionary) -> Error:
	var path: String = path_of(name)
	var present: SaveFormat.Status = _read_file(path).status
	if present == SaveFormat.Status.NEWER_VERSION:
		return ERR_FILE_UNRECOGNIZED
	var error: Error = DirAccess.make_dir_recursive_absolute(folder)
	if error != OK:
		return error
	error = _write_checked(path + TEMPORARY, SaveFormat.encode(content, newest_version()))
	if error == OK and present == SaveFormat.Status.OK:
		# A damaged save never replaces the good backup.
		error = _move(path, path + BACKUP)
	if error == OK:
		error = _move(path + TEMPORARY, path)
	if error != OK:
		_remove(path + TEMPORARY)
	return error


func delete(name: String) -> Error:
	for ending: String in [TEMPORARY, BACKUP, ""]:
		var error: Error = _remove(path_of(name) + ending)
		if error != OK:
			return error
	return OK


func _write_checked(path: String, text: String) -> Error:
	var error: Error = _write_text(path, text)
	if error != OK:
		return error
	return OK if FileAccess.get_file_as_string(path) == text else ERR_FILE_CORRUPT


## Own function, so tests can let the disk be full.
func _write_text(path: String, text: String) -> Error:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	if not file.store_string(text):
		return ERR_FILE_CANT_WRITE
	file.flush()
	var error: Error = file.get_error()
	file.close()
	return error


func _move(from: String, to: String) -> Error:
	return DirAccess.rename_absolute(from, to)


func _remove(path: String) -> Error:
	return DirAccess.remove_absolute(path) if FileAccess.file_exists(path) else OK


func _read_file(path: String) -> SaveReading:
	var reading := SaveReading.new()
	if not FileAccess.file_exists(path):
		return reading
	var decoded: Dictionary = SaveFormat.decode_bytes(FileAccess.get_file_as_bytes(path), newest_version())
	reading.status = decoded["status"]
	reading.version = decoded.get("version", 0)
	if reading.status == SaveFormat.Status.OK:
		reading.content = _migrated(decoded["content"], reading.version)
	return reading


func _migrated(content: Dictionary, version: int) -> Dictionary:
	var result: Dictionary = content
	for step: int in range(version - 1, _migrations.size()):
		result = _migrations[step].call(result)
	return result
