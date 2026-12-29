extends "res://tests/acceptance/support/player_input_cases.gd"
## Acceptance criteria 2 and 8 against the real PlayerInput and player.

## Combat Design 3: chord (held first), pressed event, expected action.
var _bindings: Array[Array] = [
	[null, DeviceEvents.mouse(MOUSE_BUTTON_LEFT), InputActions.LIGHT],
	[null, DeviceEvents.pad(JOY_BUTTON_X), InputActions.LIGHT],
	[null, DeviceEvents.mouse(MOUSE_BUTTON_RIGHT), InputActions.HEAVY],
	[null, DeviceEvents.pad(JOY_BUTTON_Y), InputActions.HEAVY],
	[null, DeviceEvents.key(KEY_SPACE), InputActions.JUMP],
	[null, DeviceEvents.pad(JOY_BUTTON_A), InputActions.JUMP],
	[null, DeviceEvents.key(KEY_SHIFT), InputActions.DASH],
	[null, DeviceEvents.pad(JOY_BUTTON_B), InputActions.DASH],
	[null, DeviceEvents.key(KEY_CTRL), InputActions.GUARD],
	[null, DeviceEvents.mouse(MOUSE_BUTTON_XBUTTON1), InputActions.GUARD],
	[null, DeviceEvents.pad(JOY_BUTTON_LEFT_SHOULDER), InputActions.GUARD],
	[null, DeviceEvents.key(KEY_E), InputActions.WEAPON_ART],
	[null, DeviceEvents.pad(JOY_BUTTON_RIGHT_SHOULDER), InputActions.WEAPON_ART],
	[null, DeviceEvents.mouse(MOUSE_BUTTON_WHEEL_DOWN), InputActions.WEAPON_NEXT],
	[null, DeviceEvents.axis(JOY_AXIS_TRIGGER_RIGHT, 1.0), InputActions.WEAPON_NEXT],
	[null, DeviceEvents.key(KEY_1), InputActions.WEAPON_1],
	[null, DeviceEvents.pad(JOY_BUTTON_DPAD_LEFT), InputActions.WEAPON_1],
	[null, DeviceEvents.key(KEY_2), InputActions.WEAPON_2],
	[null, DeviceEvents.pad(JOY_BUTTON_DPAD_UP), InputActions.WEAPON_2],
	[null, DeviceEvents.key(KEY_3), InputActions.WEAPON_3],
	[null, DeviceEvents.pad(JOY_BUTTON_DPAD_RIGHT), InputActions.WEAPON_3],
	[null, DeviceEvents.key(KEY_Q), InputActions.ESSENCE_1],
	[null, DeviceEvents.key(KEY_R), InputActions.ESSENCE_2],
	[null, DeviceEvents.key(KEY_C), InputActions.ESSENCE_3],
	[DeviceEvents.axis(JOY_AXIS_TRIGGER_LEFT, 1.0), DeviceEvents.pad(JOY_BUTTON_X), InputActions.ESSENCE_1],
	[DeviceEvents.axis(JOY_AXIS_TRIGGER_LEFT, 1.0), DeviceEvents.pad(JOY_BUTTON_Y), InputActions.ESSENCE_2],
	[DeviceEvents.axis(JOY_AXIS_TRIGGER_LEFT, 1.0), DeviceEvents.pad(JOY_BUTTON_B), InputActions.ESSENCE_3],
	[null, DeviceEvents.key(KEY_F), InputActions.SEVER],
	[DeviceEvents.axis(JOY_AXIS_TRIGGER_LEFT, 1.0), DeviceEvents.pad(JOY_BUTTON_A), InputActions.SEVER],
	[null, DeviceEvents.key(KEY_G), InputActions.CURSE_RELEASE],
	[DeviceEvents.pad(JOY_BUTTON_LEFT_STICK), DeviceEvents.pad(JOY_BUTTON_RIGHT_STICK), InputActions.CURSE_RELEASE],
]


func make_player() -> CharacterBody3D:
	return RealScenes.player(self)


func make_input() -> IntentSource:
	var input := PlayerInput.new()
	input.view_yaw_provider = func() -> float: return 0.0
	return input


func test_every_default_binding_reaches_the_buffer() -> void:
	var input: IntentSource = _add_input()
	var buffer: CountingBuffer = input.buffer
	for binding: Array in _bindings:
		buffer.pushes.clear()
		var chord := binding[0] as InputEvent
		var press := binding[1] as InputEvent
		if chord:
			await _send(input, chord)
		await _send(input, press)
		var found: Array = buffer.pushes.map(func(p: Dictionary) -> StringName: return p.action)
		assert_eq(found, [binding[2]], "%s with %s held" % [press.as_text(), chord.as_text() if chord else "nothing"])
		await _send(input, DeviceEvents.released(press))
		if chord:
			await _send(input, DeviceEvents.released(chord))


func test_movement_directions_on_both_devices() -> void:
	var input: IntentSource = _add_input()
	var directions: Array[Array] = [
		[DeviceEvents.key(KEY_W), Vector2(0.0, 1.0)],
		[DeviceEvents.key(KEY_S), Vector2(0.0, -1.0)],
		[DeviceEvents.key(KEY_A), Vector2(-1.0, 0.0)],
		[DeviceEvents.key(KEY_D), Vector2(1.0, 0.0)],
		[DeviceEvents.axis(JOY_AXIS_LEFT_Y, -1.0), Vector2(0.0, 1.0)],
		[DeviceEvents.axis(JOY_AXIS_LEFT_X, 1.0), Vector2(1.0, 0.0)],
	]
	for direction: Array in directions:
		var event := direction[0] as InputEvent
		var intent: PlayerIntent = await _send(input, event)
		assert_almost_eq(intent.move, direction[1] as Vector2, Vector2(0.01, 0.01), event.as_text())
		await _send(input, DeviceEvents.released(event))


func test_diagonal_keys_are_not_faster() -> void:
	var input: IntentSource = _add_input()
	await _send(input, DeviceEvents.key(KEY_W))
	var intent: PlayerIntent = await _send(input, DeviceEvents.key(KEY_D))
	assert_almost_eq(intent.move.length(), 1.0, 0.01, "length of W + D")
	await _send(input, DeviceEvents.key(KEY_W, false))
	await _send(input, DeviceEvents.key(KEY_D, false))


func test_lock_on_is_announced_on_both_devices() -> void:
	var input: IntentSource = _add_input()
	watch_signals(input)
	for event: InputEvent in [DeviceEvents.key(KEY_TAB), DeviceEvents.mouse(MOUSE_BUTTON_MIDDLE),
			DeviceEvents.pad(JOY_BUTTON_RIGHT_STICK)]:
		await _send(input, event)
		await _send(input, DeviceEvents.released(event))
	assert_signal_emit_count(input, "lock_on_pressed", 3)


func _add_input() -> IntentSource:
	var input: IntentSource = make_input()
	input.buffer = CountingBuffer.new()
	add_child_autofree(input)
	return input


## Sends like a device: buffered by the engine, handed over with the next frame.
func _send(input: IntentSource, event: InputEvent) -> PlayerIntent:
	Input.parse_input_event(event)
	await get_tree().process_frame
	await get_tree().physics_frame
	return input.sample()
