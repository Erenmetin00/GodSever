class_name FrameStepper extends Node
## F5 pauses and resumes, F6 runs exactly one physics tick, F7 cycles 100/50/25% speed.
##
## Slow motion runs every second or fourth tick instead of using Engine.time_scale.
## time_scale keeps the tick rate and shortens delta, while CombatClock counts whole
## frames per tick, so distances would shrink. Here every tick is the same as at full
## speed, only later. Motion looks stepped, which is acceptable for inspection.

signal mode_changed

const KEY_PAUSE: Key = KEY_F5
const KEY_STEP: Key = KEY_F6
const KEY_SLOW: Key = KEY_F7
## One of n ticks runs.
const DIVISORS: Array[int] = [1, 2, 4]

var _speed_index: int = 0
var _halted: bool = false
var _steps_waiting: int = 0
var _ticks_seen: int = 0
var _is_gating: bool = false
var _set_paused: bool = false
var _delayed_events: Array[InputEvent] = []


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	_stop_gating()


func is_halted() -> bool:
	return _halted


## 1.0, 0.5 or 0.25.
func speed() -> float:
	return 1.0 / DIVISORS[_speed_index]


func toggle_pause() -> void:
	if _is_paused_by_game():
		return
	_halted = not _halted
	_steps_waiting = 0
	_update_gating()


## Halts first if the game is still running.
func step() -> void:
	if _is_paused_by_game():
		return
	_halted = true
	_steps_waiting += 1
	_update_gating()


func cycle_speed() -> void:
	if _is_paused_by_game():
		return
	_speed_index = (_speed_index + 1) % DIVISORS.size()
	_ticks_seen = 0
	_update_gating()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and _handle_key(key.physical_keycode):
		get_viewport().set_input_as_handled()
		return
	# Paused nodes receive no events. Without this, presses between two ticks of slow
	# motion or before a single step would be lost. Function keys belong to debug tools.
	var is_debug_key: bool = key != null and key.physical_keycode >= KEY_F1 and key.physical_keycode <= KEY_F12
	if _is_gating and _set_paused and not is_debug_key and not event is InputEventMouseMotion:
		_delayed_events.append(event)
		get_viewport().set_input_as_handled()


func _handle_key(key: Key) -> bool:
	match key:
		KEY_PAUSE:
			toggle_pause()
		KEY_STEP:
			step()
		KEY_SLOW:
			cycle_speed()
		_:
			return false
	return true


func _is_paused_by_game() -> bool:
	return is_inside_tree() and get_tree().paused and not (_is_gating and _set_paused)


## Nothing is connected while the tool is unused, so it cannot affect the game.
func _update_gating() -> void:
	var needed: bool = _halted or _speed_index > 0
	if needed and not _is_gating:
		_is_gating = true
		_set_paused = false
		get_tree().physics_frame.connect(_on_tick_begins)
	elif not needed:
		_stop_gating()
	mode_changed.emit()


func _stop_gating() -> void:
	if not _is_gating:
		return
	get_tree().physics_frame.disconnect(_on_tick_begins)
	if _set_paused:
		_open()
	_is_gating = false


## physics_frame comes before all nodes of a tick, and the physics server steps after
## them. Deciding only here therefore lets both run together, exactly once per open tick.
func _on_tick_begins() -> void:
	if _is_paused_by_game():
		_halted = false
		_speed_index = 0
		_set_paused = false
		_update_gating()
		return
	var runs: bool = false
	if _halted:
		runs = _steps_waiting > 0
		_steps_waiting = maxi(_steps_waiting - 1, 0)
	else:
		runs = _ticks_seen % DIVISORS[_speed_index] == 0
		_ticks_seen += 1
	if runs:
		_open()
	else:
		_set_paused = true
		get_tree().paused = true


func _open() -> void:
	_set_paused = false
	get_tree().paused = false
	var events: Array[InputEvent] = _delayed_events.duplicate()
	_delayed_events.clear()
	for event: InputEvent in events:
		get_viewport().push_input(event)
