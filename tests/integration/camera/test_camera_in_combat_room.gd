extends GutTest
## The lines the room needs (docs/phases/phase_3/camera.md), tried with the real room, player and enemies.

const ROOM: String = "res://scenes/test/combat_room.tscn"

var room: CombatRoom
var _mouse_mode: Input.MouseMode


func before_each() -> void:
	_mouse_mode = Input.mouse_mode
	room = (load(ROOM) as PackedScene).instantiate() as CombatRoom
	add_child_autofree(room)
	_wire()
	await wait_physics_frames(10)


func after_each() -> void:
	Input.mouse_mode = _mouse_mode


func _wire() -> void:
	room.input.aim_direction_provider = func(move_world: Vector3) -> Vector3:
		return room.targeting.aim_direction(room.player.global_position, -room.player.global_basis.z, move_world,
				room.camera_rig.view_origin(), room.camera_rig.view_forward())
	room.camera_rig.air_combat_provider = func() -> bool:
		return room.player.current_state() == Player.STATE_ATTACK and not room.player.motor.grounded


func _press(event: InputEvent) -> void:
	for pressed: bool in [true, false]:
		event.set("pressed", pressed)
		Input.parse_input_event(event.duplicate() as InputEvent)
		await wait_physics_frames(2)


func _click() -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	await _press(event)


func test_soft_target_reaches_the_intent() -> void:
	var dummy: Enemy = room.training_dummy
	room.player.teleport(Transform3D(Basis.IDENTITY, dummy.global_position + Vector3(1.2, 0.0, 2.0)))
	room.camera_rig.set_view(0.0, -0.2)
	await wait_physics_frames(3)
	var intent: PlayerIntent = room.input.sample()
	var expected: Vector3 = dummy.global_position - room.player.global_position
	expected.y = 0.0
	assert_almost_eq(intent.aim_direction, expected.normalized(), Vector3.ONE * 0.01)
	room.targeting.toggle_lock(room.player.global_position, room.camera_rig.view_origin(), room.camera_rig.view_forward())
	assert_eq(room.input.sample().aim_direction, Vector3.ZERO, "the lock has its own direction")


func test_a_jump_keeps_the_distance_and_an_air_attack_widens_it() -> void:
	var player: Player = room.player
	player.teleport(Transform3D(Basis.IDENTITY, player.global_position))
	await wait_physics_frames(20)
	var jump := InputEventKey.new()
	jump.physical_keycode = KEY_SPACE
	await _press(jump)
	await wait_physics_frames(6)
	assert_false(player.motor.grounded, "precondition: in the air")
	assert_almost_eq(room.camera_rig.camera_distance(), 4.2, 0.01)
	await _press(jump)
	await _click()
	var widest: float = 0.0
	for tick: int in 40:
		await wait_physics_frames(1)
		widest = maxf(widest, room.camera_rig.camera_distance())
	gut.p("double jump and air attack: up to %.2f m" % widest)
	assert_gt(widest, 4.6)
	await wait_physics_frames(150)
	assert_true(player.motor.grounded)
	assert_almost_eq(room.camera_rig.camera_distance(), 4.2, 0.02)
