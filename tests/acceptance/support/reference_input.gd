class_name ReferenceInput extends IntentSource
## Smallest device reader that passes the input tests; proves that they can pass.
## `drop_every` > 0 loses every n-th press, a deliberate defect.

const PRESSES: Dictionary[Key, StringName] = {
	KEY_SPACE: InputActions.JUMP,
	KEY_SHIFT: InputActions.DASH,
	KEY_CTRL: InputActions.GUARD,
	KEY_1: InputActions.WEAPON_1,
}

var drop_every: int = 0

var _count: int = 0
var _forward: float = 0.0


func _unhandled_input(event: InputEvent) -> void:
	var action: StringName = _action_of(event)
	if action.is_empty():
		return
	if not event.is_pressed():
		buffer.release(action)
		return
	_count += 1
	if drop_every == 0 or _count % drop_every != 0:
		buffer.push(action)


func sample() -> PlayerIntent:
	buffer.advance(1.0 / CombatClock.ticks_per_frame())
	var intent := PlayerIntent.new()
	intent.move.y = _forward
	return intent


func _action_of(event: InputEvent) -> StringName:
	if event is InputEventKey:
		var key: Key = (event as InputEventKey).physical_keycode
		if key == KEY_W:
			_forward = 1.0 if event.is_pressed() else 0.0
		return PRESSES.get(key, &"")
	if event is InputEventMouseButton:
		var button: MouseButton = (event as InputEventMouseButton).button_index
		return InputActions.LIGHT if button == MOUSE_BUTTON_LEFT else &""
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		if motion.axis == JOY_AXIS_LEFT_Y:
			_forward = -motion.axis_value
	if event is InputEventJoypadButton:
		var pad: JoyButton = (event as InputEventJoypadButton).button_index
		return {JOY_BUTTON_A: InputActions.JUMP, JOY_BUTTON_B: InputActions.DASH}.get(pad, &"")
	return &""
