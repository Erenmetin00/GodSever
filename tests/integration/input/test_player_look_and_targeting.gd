extends InputTestBase
## Camera look, lock on, target switching and press directions.


func test_mouse_look() -> void:
	_move_mouse(Vector2(100.0, 0.0))
	_move_mouse(Vector2(0.0, 40.0))
	var look: Vector2 = source.consume_look(0.01)
	assert_almost_eq(look, Vector2(0.25, -0.1), Vector2.ONE * 0.0001)
	assert_eq(source.consume_look(0.01), Vector2.ZERO, "returned once")
	source.mouse_look_enabled = false
	_move_mouse(Vector2(100.0, 0.0))
	assert_eq(source.consume_look(0.01), Vector2.ZERO)


func test_stick_look_speed_and_curve() -> void:
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	assert_almost_eq(source.consume_look(0.5).x, deg_to_rad(110.0), 0.0001)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_axis(JOY_AXIS_RIGHT_Y, -1.0)
	assert_almost_eq(source.consume_look(0.5).y, deg_to_rad(110.0), 0.0001, "stick up looks up")
	_axis(JOY_AXIS_RIGHT_Y, -0.575)
	assert_between(source.consume_look(0.5).y, 0.0, deg_to_rad(110.0) * 0.4)


func test_lock_on_from_every_device() -> void:
	_key(KEY_TAB, true)
	source.sample()
	assert_eq(lock_presses, 1)
	_mouse(MOUSE_BUTTON_MIDDLE, true)
	source.sample()
	assert_eq(lock_presses, 2)
	_button(JOY_BUTTON_RIGHT_STICK, true)
	_button(JOY_BUTTON_RIGHT_STICK, false)
	source.sample()
	assert_eq(lock_presses, 3)


func test_curse_release_chord_does_not_lock_on() -> void:
	_button(JOY_BUTTON_RIGHT_STICK, true)
	_ticks(3)
	_button(JOY_BUTTON_LEFT_STICK, true)
	source.sample()
	assert_true(source.buffer.has(A.CURSE_RELEASE))
	_button(JOY_BUTTON_RIGHT_STICK, false)
	_button(JOY_BUTTON_LEFT_STICK, false)
	_ticks(10)
	assert_eq(lock_presses, 0)


func test_flicks_request_a_target_switch() -> void:
	source.sample()
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	_ticks(10)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	source.sample()
	_move_mouse(Vector2(-300.0, 0.0))
	_ticks(30)
	assert_eq(switches, [1, -1] as Array[int])


func test_direction_is_relative_to_the_reference() -> void:
	source.reference_direction_provider = func() -> Vector3: return Vector3.FORWARD
	var expected: Dictionary[Key, BufferedInput.Direction] = {
		KEY_W: BufferedInput.Direction.TOWARD, KEY_S: BufferedInput.Direction.BACK,
		KEY_D: BufferedInput.Direction.NEUTRAL,
	}
	for code: Key in expected:
		_key(code, true)
		_mouse(MOUSE_BUTTON_RIGHT, true)
		source.sample()
		assert_eq(source.buffer.consume([A.HEAVY]).direction, expected[code])
		_mouse(MOUSE_BUTTON_RIGHT, false)
		_key(code, false)
	source.view_yaw_provider = func() -> float: return PI
	_key(KEY_W, true)
	_mouse(MOUSE_BUTTON_RIGHT, true)
	source.sample()
	assert_eq(source.buffer.consume([A.HEAVY]).direction, BufferedInput.Direction.BACK, "view turned around")


func test_lock_direction_is_flat_and_unit_length() -> void:
	assert_eq(source.sample().lock_direction, Vector3.ZERO, "without a provider")
	source.lock_direction_provider = func() -> Vector3: return Vector3(3.0, 5.0, -4.0)
	assert_almost_eq(source.sample().lock_direction, Vector3(0.6, 0.0, -0.8), Vector3.ONE * 0.0001)
	source.lock_direction_provider = func() -> Vector3: return Vector3.ZERO
	assert_eq(source.sample().lock_direction, Vector3.ZERO, "without a lock")


func test_active_gamepad_follows_deliberate_input() -> void:
	assert_eq(source.active_gamepad(), -1)
	_button(JOY_BUTTON_A, true, 2)
	assert_eq(source.active_gamepad(), 2)
	_key(KEY_W, true)
	assert_eq(source.active_gamepad(), -1)
	_button(JOY_BUTTON_A, false, 2)
	assert_eq(source.active_gamepad(), -1, "letting go is no new input")
	_axis(JOY_AXIS_LEFT_X, 0.15, 1)
	_axis(JOY_AXIS_RIGHT_Y, -0.3, 1)
	assert_eq(source.active_gamepad(), -1, "stick noise")
	_axis(JOY_AXIS_LEFT_X, -0.9, 1)
	assert_eq(source.active_gamepad(), 1)
	_move_mouse(Vector2(1.0, 0.0))
	assert_eq(source.active_gamepad(), 1, "a bumped mouse")
	_mouse(MOUSE_BUTTON_LEFT, true)
	assert_eq(source.active_gamepad(), -1)


func test_a_lost_gamepad_is_no_longer_active() -> void:
	_button(JOY_BUTTON_A, true, 1)
	Input.joy_connection_changed.emit(0, false)
	assert_eq(source.active_gamepad(), 1, "another one was unplugged")
	Input.joy_connection_changed.emit(1, false)
	assert_eq(source.active_gamepad(), -1)


func test_screen_yaw_is_the_picture_and_falls_back_to_the_camera_yaw() -> void:
	source.view_yaw_provider = func() -> float: return 1.0
	assert_eq(source.sample().screen_yaw, 1.0)
	source.screen_yaw_provider = func() -> float: return 0.7
	var intent: PlayerIntent = source.sample()
	assert_eq(intent.screen_yaw, 0.7)
	assert_eq(intent.view_yaw, 1.0, "the stick keeps its own yaw")


func test_aim_provider_gets_the_stick_but_never_back() -> void:
	var asked: Array[Vector3] = []
	source.reference_direction_provider = func() -> Vector3: return Vector3.FORWARD
	source.aim_direction_provider = func(move: Vector3) -> Vector3:
		asked.append(move)
		return Vector3(3.0, 5.0, -4.0)
	_key(KEY_D, true)
	assert_almost_eq(source.sample().aim_direction, Vector3(0.6, 0.0, -0.8), Vector3.ONE * 0.0001, "flat, unit length")
	_key(KEY_D, false)
	_key(KEY_S, true)
	source.sample()
	assert_almost_eq(asked[0], Vector3.RIGHT, Vector3.ONE * 0.0001)
	assert_eq(asked[1], Vector3.ZERO, "Back selects an attack, it is no direction to aim at")
