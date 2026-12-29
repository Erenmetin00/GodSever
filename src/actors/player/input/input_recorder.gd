class_name InputRecorder extends RefCounted
## Records what an IntentSource delivers, tick by tick, for ReplayIntentSource.
##
## Use: attach(source) before the first tick, then capture(intent) after every source.sample().
## Every call that fills or ages the buffer is stored in order. What the simulation does to the buffer (consume,
## hitstop) is not, because a replay runs the same simulation again.
##
## A tick is [move x, move y, view yaw, held flags, operations, lock direction, aim direction, screen yaw]; the
## directions are [x, y, z] or [] without a target. Yaws and frames are 64-bit floats that must come back
## bit by bit, but Godot's JSON reader is off by one bit for some of them; they are stored as hexadecimal text.

## 2: lock direction added. 3: aim direction and screen yaw added.
const VERSION: int = 3
const FLAG_DASH_HELD: int = 1
const FLAG_JUMP_HELD: int = 2
const OP_ADVANCE: String = "a"
const OP_PRESS: String = "p"
const OP_RELEASE: String = "r"

var _source: IntentSource
var _ticks: Array = []
var _operations: Array = []
var _ticks_per_second: int = 0
var _extra_window_frames: float = 0.0


## Starts a new recording. The buffer should be empty, otherwise the replay starts from a different state.
func attach(source: IntentSource) -> void:
	detach()
	_ticks = []
	_operations = []
	_source = source
	_ticks_per_second = Engine.physics_ticks_per_second
	_extra_window_frames = source.buffer.extra_window_frames
	source.buffer.advanced.connect(_on_advanced)
	source.buffer.pushed.connect(_on_pushed)
	source.buffer.released.connect(_on_released)


## Stops listening; the recording stays available.
func detach() -> void:
	if is_instance_valid(_source):
		_source.buffer.advanced.disconnect(_on_advanced)
		_source.buffer.pushed.disconnect(_on_pushed)
		_source.buffer.released.disconnect(_on_released)
	_source = null


func capture(intent: PlayerIntent) -> void:
	var flags: int = (
		(FLAG_DASH_HELD if intent.dash_held else 0) | (FLAG_JUMP_HELD if intent.jump_held else 0)
	)
	_ticks.append([
		intent.move.x, intent.move.y, encode_float(intent.view_yaw), flags, _operations,
		_encode_direction(intent.lock_direction), _encode_direction(intent.aim_direction),
		encode_float(intent.picture_yaw()),
	])
	_operations = []


func tick_count() -> int:
	return _ticks.size()


func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"ticks_per_second": _ticks_per_second,
		"extra_window_frames": _extra_window_frames,
		"ticks": _ticks.duplicate(true),
	}


func save_file(path: String) -> Error:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(to_dict(), "", true, true))
	return file.get_error()


## Empty if the file is missing or no JSON object. ReplayIntentSource.load_recording() checks the content.
static func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	return json.data


static func encode_float(value: float) -> String:
	var bytes := PackedByteArray()
	bytes.resize(8)
	bytes.encode_double(0, value)
	return bytes.hex_encode()


static func decode_float(text: String) -> float:
	return text.hex_decode().decode_double(0)


static func _encode_direction(value: Vector3) -> Array:
	return [] if value.is_zero_approx() else [value.x, value.y, value.z]


func _on_advanced(frames: float) -> void:
	_operations.append([OP_ADVANCE, encode_float(frames)])


func _on_pushed(action: StringName, direction: BufferedInput.Direction) -> void:
	_operations.append([OP_PRESS, String(action), int(direction)])


func _on_released(action: StringName) -> void:
	_operations.append([OP_RELEASE, String(action)])
