class_name DeviceEvents extends RefCounted
## Builds events as a device would send them. Keys carry both codes, because the
## bindings may use the physical position or the label.


static func key(code: Key, pressed: bool = true) -> InputEvent:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	return event


static func mouse(button: MouseButton, pressed: bool = true) -> InputEvent:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.position = Vector2(1900.0, 1060.0)
	event.global_position = event.position
	return event


static func pad(button: JoyButton, pressed: bool = true) -> InputEvent:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	event.pressure = 1.0 if pressed else 0.0
	return event


static func axis(which: JoyAxis, value: float) -> InputEvent:
	var event := InputEventJoypadMotion.new()
	event.axis = which
	event.axis_value = value
	return event


static func released(event: InputEvent) -> InputEvent:
	var copy := event.duplicate() as InputEvent
	if copy is InputEventJoypadMotion:
		copy.set(&"axis_value", 0.0)
	else:
		copy.set(&"pressed", false)
	return copy
