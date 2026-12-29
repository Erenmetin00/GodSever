extends InputTestBase
## Presses, movement, held states and the divine layer.


func test_accumulated_input_is_switched_off() -> void:
	assert_false(Input.use_accumulated_input)


func test_press_is_available_in_the_next_tick_with_age_zero() -> void:
	for rate: int in [60, 120] as Array[int]:
		Engine.physics_ticks_per_second = rate
		_key(KEY_SPACE, true)
		var intent: PlayerIntent = source.sample()
		assert_true(source.buffer.has(A.JUMP))
		assert_true(intent.jump_held)
		assert_eq(source.buffer.entries()[0].age_frames, 0.0)
		_ticks(8 * rate / 60)
		assert_true(source.buffer.has(A.JUMP), "last frame at %d Hz" % rate)
		_ticks(1)
		assert_false(source.buffer.has(A.JUMP))
		_key(KEY_SPACE, false)
		assert_false(source.sample().jump_held)


func test_reaction_in_the_running_engine_is_at_most_one_tick() -> void:
	for rate: int in [60, 120] as Array[int]:
		Engine.physics_ticks_per_second = rate
		source.buffer.reset()
		var ticker := Ticker.new()
		ticker.source = source
		add_child(ticker)
		await wait_physics_frames(2)
		ticker.count = 0
		_key(KEY_SPACE, true)
		await wait_physics_frames(5)
		assert_eq(ticker.first_seen, 1, "%d Hz" % rate)
		ticker.free()
		_key(KEY_SPACE, false)


func test_pause_lets_go_of_everything() -> void:
	_key(KEY_SHIFT, true)
	assert_true(source.sample().dash_held)
	get_tree().paused = true
	get_tree().paused = false
	assert_false(source.sample().dash_held)


func test_press_and_release_inside_one_tick_still_registers() -> void:
	_key(KEY_SHIFT, true)
	_key(KEY_SHIFT, false)
	var intent: PlayerIntent = source.sample()
	var entry: BufferedInput = source.buffer.consume([A.DASH])
	assert_not_null(entry)
	assert_false(entry.held)
	assert_false(intent.dash_held)


func test_two_inputs_in_one_tick_are_both_kept() -> void:
	_key(KEY_SPACE, true)
	_mouse(MOUSE_BUTTON_LEFT, true)
	source.sample()
	assert_true(source.buffer.has(A.JUMP))
	assert_true(source.buffer.has(A.LIGHT))


func test_every_buffered_default_reaches_the_buffer_on_both_devices() -> void:
	for action: StringName in InputBuffer.FAMILIES:
		for event: InputEvent in InputMap.action_get_events(action):
			if action == A.CURSE_RELEASE and event is InputEventJoypadButton:
				continue
			source.buffer.reset()
			var layered: bool = event is InputEventJoypadButton and InputBindings.needs_modifier(action)
			_axis(JOY_AXIS_TRIGGER_LEFT, 1.0 if layered else 0.0)
			var press: InputEvent = event.duplicate()
			press.device = 0
			if not press is InputEventJoypadMotion:
				press.set("pressed", true)
			_send(press)
			source.sample()
			assert_eq(source.buffer.entries().size(), 1, "%s: %s" % [action, event.as_text()])
			assert_true(source.buffer.has(action), "%s: %s" % [action, event.as_text()])
			source.release_all()
			source.sample()


func test_modifier_layer_with_a_real_trigger() -> void:
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.3)
	_button(JOY_BUTTON_X, true)
	source.sample()
	assert_true(source.buffer.has(A.LIGHT), "trigger not far enough")
	_button(JOY_BUTTON_X, false)
	source.buffer.reset()
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.8)
	for button: JoyButton in [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_B, JOY_BUTTON_A] as Array[JoyButton]:
		_button(button, true)
		assert_false(source.sample().dash_held)
		for action: StringName in [A.LIGHT, A.HEAVY, A.DASH, A.JUMP] as Array[StringName]:
			assert_false(source.buffer.has(action), action)
		_button(button, false)
	assert_true(source.buffer.has(A.SEVER))


func test_trigger_trembling_around_the_threshold_presses_once() -> void:
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.6)
	source.sample()
	assert_not_null(source.buffer.consume([A.WEAPON_NEXT]))
	for value: float in [0.48, 0.52, 0.45, 0.7] as Array[float]:
		_axis(JOY_AXIS_TRIGGER_RIGHT, value)
	source.sample()
	assert_false(source.buffer.has(A.WEAPON_NEXT))


func test_key_echo_is_no_press() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = true
	event.echo = true
	_send(event)
	source.sample()
	assert_false(source.buffer.has(A.WEAPON_ART))


func test_wheel_is_never_held() -> void:
	_mouse(MOUSE_BUTTON_WHEEL_DOWN, true)
	source.sample()
	assert_true(source.buffer.has(A.WEAPON_NEXT))
	assert_false(source.buffer.is_held(A.WEAPON_NEXT))


func test_keyboard_movement_and_view_yaw() -> void:
	source.view_yaw_provider = func() -> float: return 1.25
	_key(KEY_W, true)
	var intent: PlayerIntent = source.sample()
	assert_eq(intent.move, Vector2(0.0, 1.0))
	assert_eq(intent.view_yaw, 1.25)
	_key(KEY_D, true)
	assert_almost_eq(source.sample().move, Vector2(1.0, 1.0).normalized(), Vector2.ONE * 0.0001)
	_key(KEY_A, true)
	assert_eq(source.sample().move, Vector2(0.0, 1.0), "opposite keys cancel out")


func test_stick_movement_with_radial_dead_zone() -> void:
	_axis(JOY_AXIS_LEFT_X, 0.15)
	assert_eq(source.sample().move, Vector2.ZERO)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	assert_almost_eq(source.sample().move, Vector2(0.0, 1.0), Vector2.ONE * 0.0001)
	_axis(JOY_AXIS_LEFT_Y, 0.5)
	var move: Vector2 = source.sample().move
	assert_between(move.y, -0.45, -0.35)


func test_dash_held_follows_the_button() -> void:
	_button(JOY_BUTTON_B, true)
	assert_true(source.sample().dash_held)
	source.buffer.consume([A.DASH])
	_ticks(30)
	assert_true(source.sample().dash_held)
	assert_almost_eq(source.buffer.held_frames(A.DASH), 31.0, 0.001)
	_button(JOY_BUTTON_B, false)
	assert_false(source.sample().dash_held)


func test_focus_loss_lets_go_of_everything() -> void:
	for what: int in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT] as Array[int]:
		_key(KEY_W, true)
		_key(KEY_SHIFT, true)
		_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
		_move_mouse(Vector2(50.0, 0.0))
		assert_true(source.sample().dash_held)
		source.notification(what)
		var intent: PlayerIntent = source.sample()
		assert_eq(intent.move, Vector2.ZERO)
		assert_false(intent.dash_held)
		assert_false(source.buffer.is_held(A.DASH))
		assert_eq(source.consume_look(0.01), Vector2.ZERO)
		source.buffer.clear()
		_button(JOY_BUTTON_X, true)
		source.sample()
		assert_true(source.buffer.has(A.LIGHT), "modifier must not stick")
		_button(JOY_BUTTON_X, false)
		_key(KEY_SHIFT, false)
		_key(KEY_W, false)
		source.sample()


func test_disconnect_releases_only_that_gamepad() -> void:
	_axis(JOY_AXIS_LEFT_X, 1.0, 1)
	_button(JOY_BUTTON_B, true, 1)
	_key(KEY_SPACE, true)
	assert_true(source.sample().dash_held)
	Input.joy_connection_changed.emit(1, false)
	var intent: PlayerIntent = source.sample()
	assert_eq(intent.move, Vector2.ZERO)
	assert_false(intent.dash_held)
	assert_true(intent.jump_held)


func test_rebind_takes_effect_at_once() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_J
	InputBindings.rebind(A.JUMP, event)
	_key(KEY_SPACE, true)
	source.sample()
	assert_false(source.buffer.has(A.JUMP))
	_key(KEY_J, true)
	source.sample()
	assert_true(source.buffer.has(A.JUMP))


func test_interface_blocks_presses_but_not_releases() -> void:
	_key(KEY_SHIFT, true)
	assert_true(source.sample().dash_held)
	# A focused control accepts every key, so nothing reaches _unhandled_input.
	var blocker := EventBlocker.new()
	add_child_autofree(blocker)
	_key(KEY_SPACE, true)
	_key(KEY_SHIFT, false)
	var intent: PlayerIntent = source.sample()
	assert_false(source.buffer.has(A.JUMP))
	assert_false(intent.dash_held, "a swallowed release must not leave the dash held")


class EventBlocker extends Control:
	func _gui_input(_event: InputEvent) -> void:
		accept_event()

	func _ready() -> void:
		focus_mode = Control.FOCUS_ALL
		grab_focus()


## Samples like Player does and notes the first tick in which the jump is stored.
class Ticker extends Node:
	var source: PlayerInput
	var count: int = 0
	var first_seen: int = 0

	func _physics_process(_delta: float) -> void:
		count += 1
		source.sample()
		if first_seen == 0 and source.buffer.has(&"jump"):
			first_seen = count
