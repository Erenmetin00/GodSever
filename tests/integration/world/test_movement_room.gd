extends GutTest
## The complete chain: device event -> bindings -> buffer -> player -> camera, in the real test room.

const ROOM: String = "res://scenes/test/movement_room.tscn"

var room: MovementRoom
var _mouse_mode: Input.MouseMode


func before_each() -> void:
	_mouse_mode = Input.mouse_mode
	room = (load(ROOM) as PackedScene).instantiate() as MovementRoom
	add_child_autofree(room)
	await wait_physics_frames(10)


func after_each() -> void:
	Input.mouse_mode = _mouse_mode


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _button(index: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = pressed
	Input.parse_input_event(event)


func _axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)


func test_keyboard_runs_dashes_jumps_and_locks() -> void:
	var start: Vector3 = room.player.global_position
	watch_signals(room.player)
	_key(KEY_W, true)
	await wait_physics_frames(30)
	assert_lt(room.player.global_position.z, start.z - 2.0, "W runs away from the camera")
	_key(KEY_SHIFT, true)
	await wait_physics_frames(4)
	assert_eq(room.player.current_state(), Player.STATE_DASH)
	await wait_physics_frames(25)
	assert_true(room.player.is_sprinting(), "holding dash sprints")
	_key(KEY_SHIFT, false)
	_key(KEY_SPACE, true)
	await wait_physics_frames(3)
	_key(KEY_SPACE, false)
	_key(KEY_W, false)
	assert_signal_emitted(room.player, "jumped")
	_key(KEY_TAB, true)
	await wait_physics_frames(3)
	_key(KEY_TAB, false)
	assert_not_null(room.targeting.locked_target())


func test_gamepad_runs_dashes_jumps_and_locks() -> void:
	var start: Vector3 = room.player.global_position
	watch_signals(room.player)
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await wait_physics_frames(30)
	assert_lt(room.player.global_position.z, start.z - 2.0, "stick up runs away from the camera")
	_button(JOY_BUTTON_B, true)
	await wait_physics_frames(4)
	assert_eq(room.player.current_state(), Player.STATE_DASH)
	_button(JOY_BUTTON_B, false)
	await wait_physics_frames(25)
	_button(JOY_BUTTON_A, true)
	await wait_physics_frames(3)
	_button(JOY_BUTTON_A, false)
	assert_signal_emitted(room.player, "jumped")
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	_button(JOY_BUTTON_RIGHT_STICK, true)
	await wait_physics_frames(10)
	_button(JOY_BUTTON_RIGHT_STICK, false)
	await wait_physics_frames(2)
	assert_not_null(room.targeting.locked_target())


func test_right_stick_turns_the_view_and_running_follows_it() -> void:
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	await wait_seconds(0.4)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	assert_lt(room.camera_rig.view_yaw(), -0.3, "stick right looks right")
	var start: Vector3 = room.player.global_position
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await wait_physics_frames(30)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	var direction: Vector3 = (room.player.global_position - start).normalized()
	assert_gt(direction.dot(room.camera_rig.view_forward() * Vector3(1, 0, 1)), 0.9)


func test_falling_out_of_the_world_returns_to_the_start() -> void:
	room.player.teleport(Transform3D(Basis.IDENTITY, Vector3(0, -20, 0)))
	await wait_physics_frames(5)
	assert_gt(room.player.global_position.y, -1.0)
