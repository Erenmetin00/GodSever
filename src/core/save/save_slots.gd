class_name SaveSlots extends RefCounted
## Three slots for progress plus settings. A plain object that the room owns, no autoload.

const FOLDER: String = "user://saves"
const COUNT: int = 3
const SETTINGS: String = "settings"

var _progress: SaveStore
var _settings: SaveStore


## Tests pass their own folder, so that real saves are never touched.
func _init(folder: String = FOLDER) -> void:
	_progress = SaveStore.new(folder, progress_migrations())
	_settings = SaveStore.new(folder, settings_migrations())


## One function per step from version N to N + 1, never changed again after a release. Each needs a stored test file
## of version N in tests/unit/save/files.
static func progress_migrations() -> Array[Callable]:
	return []


static func settings_migrations() -> Array[Callable]:
	return []


## slot is 0 to 2. For menus: status, version and whether the backup had to help.
func read_slot(slot: int) -> SaveReading:
	return _progress.read(_name_of(slot)) if _is_slot(slot) else SaveReading.new()


## Empty progress if there is nothing readable; ask read_slot() for the reason.
func load_progress(slot: int) -> ProgressData:
	return ProgressData.from_content(read_slot(slot).content)


func save_progress(slot: int, data: ProgressData) -> Error:
	return _progress.write(_name_of(slot), data.to_content()) if _is_slot(slot) else ERR_INVALID_PARAMETER


func delete_slot(slot: int) -> Error:
	return _progress.delete(_name_of(slot)) if _is_slot(slot) else ERR_INVALID_PARAMETER


func load_settings() -> SettingsData:
	return SettingsData.from_content(_settings.read(SETTINGS).content)


func save_settings(data: SettingsData) -> Error:
	return _settings.write(SETTINGS, data.to_content())


static func _is_slot(slot: int) -> bool:
	return slot >= 0 and slot < COUNT


static func _name_of(slot: int) -> String:
	return "slot_%d" % (slot + 1)
