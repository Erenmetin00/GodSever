class_name InputBindings extends RefCounted
## Default bindings (Combat Design 3), rebinding, conflicts and saving. The InputMap is the only store.
##
## A binding is written as text, the same in code, in saves and in conflict checks:
## "key:<physical keycode>", "mouse:<button>", "joy_button:<button>", "joy_axis:<axis>:<+ or ->".
## Physical keycodes keep WASD in place on every keyboard layout.
##
## The InputMap cannot express two things, so only PlayerInput may turn these actions into presses:
## - LAYERED actions share gamepad buttons with others and count only while the divine modifier is held,
##   unless they were bound "direct" (single-button alternative, GDD 9).
## - CURSE_RELEASE with two or more gamepad buttons is a chord; with one it is a plain button.

enum DeviceType { KEYBOARD_MOUSE, GAMEPAD }

const VERSION: int = 1
const STICK_DEAD_ZONE: float = 0.2
## Triggers count as pressed from here on.
const PRESS_THRESHOLD: float = 0.5
const DEVICE_KEYS: Dictionary[DeviceType, String] = {
	DeviceType.KEYBOARD_MOUSE: "keyboard_mouse", DeviceType.GAMEPAD: "gamepad",
}
const LAYERED: Array[StringName] = [
	InputActions.ESSENCE_1, InputActions.ESSENCE_2, InputActions.ESSENCE_3, InputActions.SEVER,
]
const STICK_ACTIONS: Array[StringName] = [
	InputActions.MOVE_LEFT, InputActions.MOVE_RIGHT, InputActions.MOVE_FORWARD, InputActions.MOVE_BACK,
	InputActions.LOOK_LEFT, InputActions.LOOK_RIGHT, InputActions.LOOK_UP, InputActions.LOOK_DOWN,
]
## KEY_SHIFT and KEY_CTRL stand for both sides: some keyboards and remote tools do not report the side.
const DEFAULTS: Dictionary[StringName, Array] = {
	InputActions.MOVE_LEFT: ["key:%d" % KEY_A, "joy_axis:%d:-" % JOY_AXIS_LEFT_X],
	InputActions.MOVE_RIGHT: ["key:%d" % KEY_D, "joy_axis:%d:+" % JOY_AXIS_LEFT_X],
	InputActions.MOVE_FORWARD: ["key:%d" % KEY_W, "joy_axis:%d:-" % JOY_AXIS_LEFT_Y],
	InputActions.MOVE_BACK: ["key:%d" % KEY_S, "joy_axis:%d:+" % JOY_AXIS_LEFT_Y],
	InputActions.LOOK_LEFT: ["joy_axis:%d:-" % JOY_AXIS_RIGHT_X],
	InputActions.LOOK_RIGHT: ["joy_axis:%d:+" % JOY_AXIS_RIGHT_X],
	InputActions.LOOK_UP: ["joy_axis:%d:-" % JOY_AXIS_RIGHT_Y],
	InputActions.LOOK_DOWN: ["joy_axis:%d:+" % JOY_AXIS_RIGHT_Y],
	InputActions.LIGHT: ["mouse:%d" % MOUSE_BUTTON_LEFT, "joy_button:%d" % JOY_BUTTON_X],
	InputActions.HEAVY: ["mouse:%d" % MOUSE_BUTTON_RIGHT, "joy_button:%d" % JOY_BUTTON_Y],
	InputActions.JUMP: ["key:%d" % KEY_SPACE, "joy_button:%d" % JOY_BUTTON_A],
	InputActions.DASH: ["key:%d" % KEY_SHIFT, "joy_button:%d" % JOY_BUTTON_B],
	InputActions.GUARD: [
		"key:%d" % KEY_CTRL, "mouse:%d" % MOUSE_BUTTON_XBUTTON1, "joy_button:%d" % JOY_BUTTON_LEFT_SHOULDER,
	],
	InputActions.WEAPON_ART: ["key:%d" % KEY_E, "joy_button:%d" % JOY_BUTTON_RIGHT_SHOULDER],
	InputActions.WEAPON_NEXT: [
		"mouse:%d" % MOUSE_BUTTON_WHEEL_UP, "mouse:%d" % MOUSE_BUTTON_WHEEL_DOWN,
		"joy_axis:%d:+" % JOY_AXIS_TRIGGER_RIGHT,
	],
	InputActions.WEAPON_1: ["key:%d" % KEY_1, "joy_button:%d" % JOY_BUTTON_DPAD_LEFT],
	InputActions.WEAPON_2: ["key:%d" % KEY_2, "joy_button:%d" % JOY_BUTTON_DPAD_UP],
	InputActions.WEAPON_3: ["key:%d" % KEY_3, "joy_button:%d" % JOY_BUTTON_DPAD_RIGHT],
	InputActions.DIVINE_MODIFIER: ["joy_axis:%d:+" % JOY_AXIS_TRIGGER_LEFT],
	InputActions.ESSENCE_1: ["key:%d" % KEY_Q, "joy_button:%d" % JOY_BUTTON_X],
	InputActions.ESSENCE_2: ["key:%d" % KEY_R, "joy_button:%d" % JOY_BUTTON_Y],
	InputActions.ESSENCE_3: ["key:%d" % KEY_C, "joy_button:%d" % JOY_BUTTON_B],
	InputActions.SEVER: ["key:%d" % KEY_F, "joy_button:%d" % JOY_BUTTON_A],
	InputActions.CURSE_RELEASE: [
		"key:%d" % KEY_G, "joy_button:%d" % JOY_BUTTON_LEFT_STICK, "joy_button:%d" % JOY_BUTTON_RIGHT_STICK,
	],
	InputActions.LOCK_ON: [
		"mouse:%d" % MOUSE_BUTTON_MIDDLE, "key:%d" % KEY_TAB, "joy_button:%d" % JOY_BUTTON_RIGHT_STICK,
	],
	InputActions.SALVE: ["key:%d" % KEY_4, "joy_button:%d" % JOY_BUTTON_DPAD_DOWN],
}

## Layered actions that need no modifier on the gamepad.
static var _direct: Array[StringName] = []


static func actions() -> Array[StringName]:
	return DEFAULTS.keys()


## Adds what is missing. Safe to call from every scene, because existing rebinds stay.
static func install_defaults() -> void:
	for action: StringName in DEFAULTS:
		if not InputMap.has_action(action):
			reset_action(action)


static func reset() -> void:
	_direct.clear()
	for action: StringName in DEFAULTS:
		reset_action(action)


static func reset_action(action: StringName) -> void:
	_direct.erase(action)
	var dead_zone: float = STICK_DEAD_ZONE if action in STICK_ACTIONS else PRESS_THRESHOLD
	if not InputMap.has_action(action):
		InputMap.add_action(action, dead_zone)
	InputMap.action_set_deadzone(action, dead_zone)
	InputMap.action_erase_events(action)
	for source: String in DEFAULTS[action]:
		InputMap.action_add_event(action, InputSource.to_event(source))


static func sources(action: StringName, device: DeviceType) -> Array[String]:
	var result: Array[String] = []
	for event: InputEvent in InputMap.action_get_events(action):
		var source: String = InputSource.of(event)
		if not source.is_empty() and InputSource.device_type(source) == device:
			result.append(source)
	return result


static func needs_modifier(action: StringName) -> bool:
	return action in LAYERED and action not in _direct


## The gamepad buttons that must go down together for Curse Release; empty if it is a single button.
static func chord_sources() -> Array[String]:
	var bound: Array[String] = sources(InputActions.CURSE_RELEASE, DeviceType.GAMEPAD)
	if bound.size() < 2:
		bound.clear()
	return bound


## Actions a source triggers by itself, in the divine layer or in the base layer. Chords are not included.
static func actions_for(source: String, divine_layer: bool) -> Array[StringName]:
	var result: Array[StringName] = []
	var device: DeviceType = InputSource.device_type(source)
	for action: StringName in DEFAULTS:
		if source not in sources(action, device):
			continue
		if action == InputActions.CURSE_RELEASE and source in chord_sources():
			continue
		var layered: bool = device == DeviceType.GAMEPAD and needs_modifier(action)
		if layered == divine_layer:
			result.append(action)
	return result


## Actions that would react to the same press if `event` became the binding of `action`.
static func conflicts(action: StringName, event: InputEvent, direct: bool = false) -> Array[StringName]:
	var source: String = InputSource.of(event)
	if source.is_empty():
		return []
	var layered: bool = (
		InputSource.device_type(source) == DeviceType.GAMEPAD and action in LAYERED and not direct
	)
	var result: Array[StringName] = actions_for(source, layered)
	result.erase(action)
	return result


## Replaces all bindings of the action for the device type of `event`. Returns false and changes nothing if the
## event cannot be bound, or if it conflicts and `replace_conflicts` is off; with it, the others lose the source.
## `direct` binds a layered gamepad action to a button of its own, without the modifier.
static func rebind(
	action: StringName, event: InputEvent, replace_conflicts: bool = false, direct: bool = false
) -> bool:
	var source: String = InputSource.of(event)
	if source.is_empty() or not DEFAULTS.has(action):
		return false
	var others: Array[StringName] = conflicts(action, event, direct)
	if not others.is_empty() and not replace_conflicts:
		return false
	var device: DeviceType = InputSource.device_type(source)
	for other: StringName in others:
		var kept: Array[String] = sources(other, device)
		kept.erase(source)
		_set_sources(other, device, kept)
	_set_sources(action, device, [source])
	if device == DeviceType.GAMEPAD:
		_direct.erase(action)
		if direct and action in LAYERED:
			_direct.append(action)
	return true


static func to_dict() -> Dictionary:
	var bindings: Dictionary = {}
	for action: StringName in DEFAULTS:
		var per_device: Dictionary = {}
		for device: DeviceType in DEVICE_KEYS:
			per_device[DEVICE_KEYS[device]] = Array(sources(action, device), TYPE_NIL, &"", null)
		bindings[String(action)] = per_device
	var direct: Array = _direct.map(func(action: StringName) -> String: return String(action))
	direct.sort()
	return {"version": VERSION, "bindings": bindings, "direct": direct}


## Applies saved bindings. Unknown actions are ignored and missing ones get their defaults, so saves survive
## updates. Returns false and changes nothing if the data are damaged.
static func from_dict(data: Dictionary) -> bool:
	if not _is_valid(data):
		return false
	reset()
	var bindings: Dictionary = data["bindings"]
	for key: String in bindings:
		var action := StringName(key)
		if not DEFAULTS.has(action):
			continue
		for device: DeviceType in DEVICE_KEYS:
			if bindings[key].has(DEVICE_KEYS[device]):
				_set_sources(action, device, Array(bindings[key][DEVICE_KEYS[device]], TYPE_STRING, &"", null))
	for key: Variant in data.get("direct", []):
		if StringName(str(key)) in LAYERED:
			_direct.append(StringName(str(key)))
	return true


static func _is_valid(data: Dictionary) -> bool:
	var version: Variant = data.get("version")
	# JSON turns every number into a float.
	if not (version is float or version is int) or int(version) != VERSION:
		return false
	if not data.get("bindings") is Dictionary or not data.get("direct", []) is Array:
		return false
	for per_device: Variant in data["bindings"].values():
		if not per_device is Dictionary:
			return false
		for device: DeviceType in DEVICE_KEYS:
			var list: Variant = per_device.get(DEVICE_KEYS[device], [])
			if not list is Array:
				return false
			for source: Variant in list:
				if not source is String or not InputSource.is_valid(source, device):
					return false
	return true


static func _set_sources(action: StringName, device: DeviceType, new_sources: Array[String]) -> void:
	for event: InputEvent in InputMap.action_get_events(action):
		var source: String = InputSource.of(event)
		if not source.is_empty() and InputSource.device_type(source) == device:
			InputMap.action_erase_event(action, event)
	for source: String in new_sources:
		InputMap.action_add_event(action, InputSource.to_event(source))
