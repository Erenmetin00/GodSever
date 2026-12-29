class_name InputSource extends RefCounted
## Converts between InputEvents and the binding text described in InputBindings.

const ANY_DEVICE: int = -1


## Empty if the event cannot be bound.
static func of(event: InputEvent) -> String:
	if event is InputEventKey:
		var key: InputEventKey = event
		# Some virtual keyboards deliver no physical code.
		var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		return "key:%d" % code if code != KEY_NONE else ""
	if event is InputEventMouseButton:
		return "mouse:%d" % (event as InputEventMouseButton).button_index
	if event is InputEventJoypadButton:
		return "joy_button:%d" % (event as InputEventJoypadButton).button_index
	if event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event
		return axis(motion.axis, motion.axis_value >= 0.0)
	return ""


static func axis(index: JoyAxis, positive: bool) -> String:
	return "joy_axis:%d:%s" % [index, "+" if positive else "-"]


static func device_type(source: String) -> InputBindings.DeviceType:
	return (
		InputBindings.DeviceType.GAMEPAD if source.begins_with("joy_")
		else InputBindings.DeviceType.KEYBOARD_MOUSE
	)


static func is_valid(source: String, device: InputBindings.DeviceType) -> bool:
	var parts: PackedStringArray = source.split(":")
	if parts.size() < 2 or not parts[1].is_valid_int() or int(parts[1]) < 0 or device_type(source) != device:
		return false
	match parts[0]:
		"key", "mouse":
			return parts.size() == 2 and int(parts[1]) > 0
		"joy_button":
			return parts.size() == 2 and int(parts[1]) < JOY_BUTTON_MAX
		"joy_axis":
			return parts.size() == 3 and int(parts[1]) < JOY_AXIS_MAX and parts[2] in ["+", "-"]
	return false


## Expects a valid source.
static func to_event(source: String) -> InputEvent:
	var parts: PackedStringArray = source.split(":")
	var code: int = int(parts[1])
	var event: InputEvent
	match parts[0]:
		"key":
			var key := InputEventKey.new()
			key.physical_keycode = code as Key
			event = key
		"mouse":
			var button := InputEventMouseButton.new()
			button.button_index = code as MouseButton
			event = button
		"joy_button":
			var button := InputEventJoypadButton.new()
			button.button_index = code as JoyButton
			event = button
		_:
			var motion := InputEventJoypadMotion.new()
			motion.axis = code as JoyAxis
			motion.axis_value = 1.0 if parts[2] == "+" else -1.0
			event = motion
	event.device = ANY_DEVICE
	return event
