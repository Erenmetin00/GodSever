extends GutTest
## Defaults of Combat Design 3, rebinding and serialisation.

const A := preload("res://src/core/input_actions.gd")
const KBM := InputBindings.DeviceType.KEYBOARD_MOUSE
const PAD := InputBindings.DeviceType.GAMEPAD
const TEST_FILE := "user://test_bindings.json"


func before_each() -> void:
	InputBindings.reset()


func after_all() -> void:
	InputBindings.reset()
	DirAccess.remove_absolute(TEST_FILE)


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	return event


func _button(index: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = true
	return event


func _expect(action: StringName, device: InputBindings.DeviceType, expected: Array[String]) -> void:
	assert_eq(InputBindings.sources(action, device), expected, "%s on %d" % [action, device])


func test_keyboard_and_mouse_defaults() -> void:
	var keys: Dictionary[StringName, Key] = {
		A.MOVE_FORWARD: KEY_W, A.MOVE_LEFT: KEY_A, A.MOVE_BACK: KEY_S, A.MOVE_RIGHT: KEY_D,
		A.JUMP: KEY_SPACE, A.DASH: KEY_SHIFT, A.WEAPON_ART: KEY_E,
		A.WEAPON_1: KEY_1, A.WEAPON_2: KEY_2, A.WEAPON_3: KEY_3, A.SALVE: KEY_4,
		A.ESSENCE_1: KEY_Q, A.ESSENCE_2: KEY_R, A.ESSENCE_3: KEY_C, A.SEVER: KEY_F, A.CURSE_RELEASE: KEY_G,
	}
	for action: StringName in keys:
		_expect(action, KBM, ["key:%d" % keys[action]])
	_expect(A.GUARD, KBM, ["key:%d" % KEY_CTRL, "mouse:%d" % MOUSE_BUTTON_XBUTTON1])
	_expect(A.LIGHT, KBM, ["mouse:%d" % MOUSE_BUTTON_LEFT])
	_expect(A.HEAVY, KBM, ["mouse:%d" % MOUSE_BUTTON_RIGHT])
	_expect(A.WEAPON_NEXT, KBM, ["mouse:%d" % MOUSE_BUTTON_WHEEL_UP, "mouse:%d" % MOUSE_BUTTON_WHEEL_DOWN])
	_expect(A.LOCK_ON, KBM, ["mouse:%d" % MOUSE_BUTTON_MIDDLE, "key:%d" % KEY_TAB])
	_expect(A.DIVINE_MODIFIER, KBM, [])


func test_gamepad_defaults() -> void:
	var buttons: Dictionary[StringName, JoyButton] = {
		A.LIGHT: JOY_BUTTON_X, A.HEAVY: JOY_BUTTON_Y, A.JUMP: JOY_BUTTON_A, A.DASH: JOY_BUTTON_B,
		A.GUARD: JOY_BUTTON_LEFT_SHOULDER, A.WEAPON_ART: JOY_BUTTON_RIGHT_SHOULDER,
		A.WEAPON_1: JOY_BUTTON_DPAD_LEFT, A.WEAPON_2: JOY_BUTTON_DPAD_UP, A.WEAPON_3: JOY_BUTTON_DPAD_RIGHT,
		A.SALVE: JOY_BUTTON_DPAD_DOWN, A.ESSENCE_1: JOY_BUTTON_X, A.ESSENCE_2: JOY_BUTTON_Y,
		A.ESSENCE_3: JOY_BUTTON_B, A.SEVER: JOY_BUTTON_A, A.LOCK_ON: JOY_BUTTON_RIGHT_STICK,
	}
	for action: StringName in buttons:
		_expect(action, PAD, ["joy_button:%d" % buttons[action]])
	_expect(A.CURSE_RELEASE, PAD, ["joy_button:%d" % JOY_BUTTON_LEFT_STICK, "joy_button:%d" % JOY_BUTTON_RIGHT_STICK])
	_expect(A.DIVINE_MODIFIER, PAD, ["joy_axis:%d:+" % JOY_AXIS_TRIGGER_LEFT])
	_expect(A.WEAPON_NEXT, PAD, ["joy_axis:%d:+" % JOY_AXIS_TRIGGER_RIGHT])
	_expect(A.MOVE_LEFT, PAD, ["joy_axis:0:-"])
	_expect(A.MOVE_RIGHT, PAD, ["joy_axis:0:+"])
	_expect(A.MOVE_FORWARD, PAD, ["joy_axis:1:-"])
	_expect(A.MOVE_BACK, PAD, ["joy_axis:1:+"])
	_expect(A.LOOK_LEFT, PAD, ["joy_axis:2:-"])
	_expect(A.LOOK_RIGHT, PAD, ["joy_axis:2:+"])
	_expect(A.LOOK_UP, PAD, ["joy_axis:3:-"])
	_expect(A.LOOK_DOWN, PAD, ["joy_axis:3:+"])


func test_every_action_constant_is_installed() -> void:
	var constants: Dictionary = (load("res://src/core/input_actions.gd") as Script).get_script_constant_map()
	assert_gt(constants.size(), 20)
	for action: StringName in constants.values():
		assert_true(InputMap.has_action(action), action)
		assert_true(action in InputBindings.actions(), action)


func test_install_is_idempotent_and_keeps_rebinds() -> void:
	InputBindings.rebind(A.JUMP, _key(KEY_J))
	var before: Dictionary = InputBindings.to_dict()
	InputBindings.install_defaults()
	InputBindings.install_defaults()
	assert_eq(InputBindings.to_dict(), before)
	assert_eq(InputMap.action_get_events(A.JUMP).size(), 2)


func test_dead_zones() -> void:
	assert_almost_eq(InputMap.action_get_deadzone(A.MOVE_LEFT), InputBindings.STICK_DEAD_ZONE, 0.0001)
	assert_almost_eq(InputMap.action_get_deadzone(A.DIVINE_MODIFIER), InputBindings.PRESS_THRESHOLD, 0.0001)


func test_input_map_accepts_any_gamepad() -> void:
	var event: InputEventJoypadButton = _button(JOY_BUTTON_X)
	event.device = 3
	assert_true(InputMap.event_is_action(event, A.LIGHT))


func test_defaults_have_no_conflicts() -> void:
	for action: StringName in InputBindings.actions():
		for event: InputEvent in InputMap.action_get_events(action):
			if InputSource.of(event) in InputBindings.chord_sources() and action == A.CURSE_RELEASE:
				# conflicts() asks about a single button, and R3 alone would clash with lock on.
				continue
			assert_eq(InputBindings.conflicts(action, event), [] as Array[StringName], action)


func test_rebind_changes_only_one_device_type() -> void:
	assert_true(InputBindings.rebind(A.GUARD, _key(KEY_V)))
	_expect(A.GUARD, KBM, ["key:%d" % KEY_V])
	_expect(A.GUARD, PAD, ["joy_button:%d" % JOY_BUTTON_LEFT_SHOULDER])


func test_conflict_is_refused_and_changes_nothing() -> void:
	var before: Dictionary = InputBindings.to_dict()
	assert_eq(InputBindings.conflicts(A.JUMP, _key(KEY_E)), [A.WEAPON_ART] as Array[StringName])
	assert_false(InputBindings.rebind(A.JUMP, _key(KEY_E)))
	assert_eq(InputBindings.to_dict(), before)


func test_replacing_a_conflict_unbinds_the_other_action() -> void:
	assert_true(InputBindings.rebind(A.JUMP, _key(KEY_E), true))
	_expect(A.JUMP, KBM, ["key:%d" % KEY_E])
	_expect(A.WEAPON_ART, KBM, [])


func test_divine_layer_is_separate_from_the_base_layer() -> void:
	assert_true(InputBindings.rebind(A.ESSENCE_1, _button(JOY_BUTTON_LEFT_SHOULDER)), "LT + LB is not Guard")
	assert_eq(InputBindings.conflicts(A.ESSENCE_1, _button(JOY_BUTTON_Y)), [A.ESSENCE_2] as Array[StringName])


func test_chord_does_not_conflict_but_a_single_button_does() -> void:
	assert_eq(InputBindings.conflicts(A.CURSE_RELEASE, _button(JOY_BUTTON_RIGHT_STICK)), [A.LOCK_ON] as Array[StringName])
	assert_eq(InputBindings.conflicts(A.LOCK_ON, _button(JOY_BUTTON_RIGHT_STICK)), [] as Array[StringName])


func test_direct_binding_leaves_the_divine_layer() -> void:
	assert_false(InputBindings.rebind(A.ESSENCE_1, _button(JOY_BUTTON_X), false, true))
	assert_true(InputBindings.rebind(A.ESSENCE_1, _button(JOY_BUTTON_PADDLE1), false, true))
	assert_false(InputBindings.needs_modifier(A.ESSENCE_1))
	assert_true(InputBindings.needs_modifier(A.ESSENCE_2))


func test_unsupported_event_or_action_is_refused() -> void:
	assert_false(InputBindings.rebind(A.JUMP, InputEventMouseMotion.new()))
	assert_false(InputBindings.rebind(&"no_such_action", _key(KEY_J)))


func test_round_trip_through_json_text() -> void:
	InputBindings.rebind(A.JUMP, _key(KEY_J))
	InputBindings.rebind(A.CURSE_RELEASE, _button(JOY_BUTTON_BACK))
	InputBindings.rebind(A.ESSENCE_1, _button(JOY_BUTTON_PADDLE1), false, true)
	var saved: Dictionary = InputBindings.to_dict()
	var file: FileAccess = FileAccess.open(TEST_FILE, FileAccess.WRITE)
	file.store_string(JSON.stringify(saved))
	file.close()
	InputBindings.reset()
	assert_ne(InputBindings.to_dict(), saved)
	assert_true(InputBindings.from_dict(JSON.parse_string(FileAccess.get_file_as_string(TEST_FILE))))
	assert_eq(InputBindings.to_dict(), saved)
	assert_false(InputBindings.needs_modifier(A.ESSENCE_1))


func test_broken_data_is_refused_and_changes_nothing() -> void:
	InputBindings.rebind(A.JUMP, _key(KEY_J))
	var before: Dictionary = InputBindings.to_dict()
	var broken: Array[Dictionary] = [
		{}, {"version": 99, "bindings": {}}, {"version": 1, "bindings": []},
		{"version": 1, "bindings": {"jump": {"keyboard_mouse": ["key:abc"]}}},
		{"version": 1, "bindings": {"jump": {"keyboard_mouse": ["joy_button:1"]}}},
		{"version": 1, "bindings": {"jump": {"gamepad": ["joy_axis:1"]}}},
		{"version": 1, "bindings": {"jump": {"gamepad": 7}}},
		{"version": 1, "bindings": {}, "direct": 5},
	]
	for data: Dictionary in broken:
		assert_false(InputBindings.from_dict(data), str(data))
		assert_eq(InputBindings.to_dict(), before)


func test_unknown_actions_are_ignored_and_missing_ones_get_defaults() -> void:
	InputBindings.rebind(A.JUMP, _key(KEY_J))
	assert_true(InputBindings.from_dict({"version": 1, "bindings": {"from_the_future": {"gamepad": []}}}))
	_expect(A.JUMP, KBM, ["key:%d" % KEY_SPACE])


func test_reset_of_one_action() -> void:
	InputBindings.rebind(A.JUMP, _key(KEY_J))
	InputBindings.rebind(A.DASH, _key(KEY_K))
	InputBindings.reset_action(A.JUMP)
	_expect(A.JUMP, KBM, ["key:%d" % KEY_SPACE])
	_expect(A.DASH, KBM, ["key:%d" % KEY_K])
