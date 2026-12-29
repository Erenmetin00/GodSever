class_name ReplayIntentSource extends IntentSource
## Plays a recording of InputRecorder. Reads no device, so every run gives the same intents and presses.
## The simulation must run at the tick rate of the recording.

signal finished

const HEX_FLOAT_LENGTH: int = 16

var _ticks: Array = []
var _index: int = 0


## Returns false and keeps the old recording if the data are damaged, of another version or for another tick rate.
func load_recording(data: Dictionary) -> bool:
	if not _is_valid(data):
		return false
	if int(data["ticks_per_second"]) != Engine.physics_ticks_per_second:
		push_warning("Recording needs %d physics ticks per second" % int(data["ticks_per_second"]))
		return false
	_ticks = data["ticks"].duplicate(true)
	buffer.extra_window_frames = data["extra_window_frames"]
	restart()
	return true


func restart() -> void:
	_index = 0
	buffer.reset()


func tick_count() -> int:
	return _ticks.size()


func is_finished() -> bool:
	return _index >= _ticks.size()


## After the end: neutral intents, nothing held, and the buffer keeps aging.
func sample() -> PlayerIntent:
	var intent := PlayerIntent.new()
	if is_finished():
		buffer.advance(CombatClock.frames_per_tick())
		for action: StringName in buffer.held_actions():
			buffer.release(action)
		return intent
	var tick: Array = _ticks[_index]
	_index += 1
	intent.move = Vector2(tick[0], tick[1])
	intent.view_yaw = InputRecorder.decode_float(tick[2])
	var flags: int = int(tick[3])
	intent.dash_held = flags & InputRecorder.FLAG_DASH_HELD != 0
	intent.jump_held = flags & InputRecorder.FLAG_JUMP_HELD != 0
	var lock: Array = tick[5]
	if not lock.is_empty():
		intent.lock_direction = Vector3(lock[0], lock[1], lock[2])
	for operation: Array in tick[4]:
		_apply(operation)
	if is_finished():
		finished.emit()
	return intent


func _apply(operation: Array) -> void:
	match operation[0]:
		InputRecorder.OP_ADVANCE:
			buffer.advance(InputRecorder.decode_float(operation[1]))
		InputRecorder.OP_PRESS:
			buffer.push(StringName(operation[1]), int(operation[2]) as BufferedInput.Direction)
		InputRecorder.OP_RELEASE:
			buffer.release(StringName(operation[1]))


static func _is_number(value: Variant) -> bool:
	return value is float or value is int


static func _is_valid(data: Dictionary) -> bool:
	for key: String in ["version", "ticks_per_second", "extra_window_frames"] as Array[String]:
		if not _is_number(data.get(key)):
			return false
	if int(data["version"]) != InputRecorder.VERSION or not data.get("ticks") is Array:
		return false
	return data["ticks"].all(_is_valid_tick)


static func _is_valid_tick(tick: Variant) -> bool:
	if not tick is Array or tick.size() != 6 or not tick[4] is Array or not _is_valid_lock(tick[5]):
		return false
	if not (_is_number(tick[0]) and _is_number(tick[1]) and _is_hex_float(tick[2]) and _is_number(tick[3])):
		return false
	return tick[4].all(_is_valid_operation)


static func _is_valid_lock(lock: Variant) -> bool:
	return lock is Array and lock.size() in [0, 3] and lock.all(_is_number)


static func _is_valid_operation(operation: Variant) -> bool:
	if not operation is Array or operation.size() < 2 or not operation[1] is String:
		return false
	match operation[0]:
		InputRecorder.OP_ADVANCE:
			return _is_hex_float(operation[1])
		InputRecorder.OP_PRESS:
			return operation.size() == 3 and _is_number(operation[2])
		InputRecorder.OP_RELEASE:
			return true
	return false


static func _is_hex_float(value: Variant) -> bool:
	return value is String and value.length() == HEX_FLOAT_LENGTH and value.is_valid_hex_number()
