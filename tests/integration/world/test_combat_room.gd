extends GutTest
## The room Phase 2 is played in: real input events, real weapon, real enemies.

const ROOM: String = "res://scenes/test/combat_room.tscn"

var room: CombatRoom
var _mouse_mode: Input.MouseMode


func before_each() -> void:
	_mouse_mode = Input.mouse_mode
	room = (load(ROOM) as PackedScene).instantiate() as CombatRoom
	add_child_autofree(room)
	await wait_physics_frames(10)


func after_each() -> void:
	Input.mouse_mode = _mouse_mode


func _click(button: MouseButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await wait_physics_frames(2)


func _place_before(enemy: Enemy, distance_m: float) -> void:
	var at: Vector3 = enemy.global_position + Vector3(0.0, 0.0, distance_m)
	room.player.teleport(Transform3D(Basis.IDENTITY, at))
	await wait_physics_frames(3)


func test_everyone_fights_in_the_same_arena() -> void:
	assert_eq(room.director.context.actors.size(), 4, "Kael, two dummies and a Levy")
	assert_eq(room.player.weapon.actions.size(), 16)


func test_a_mouse_click_hits_the_training_dummy() -> void:
	watch_signals(room.director.context)
	await _place_before(room.training_dummy, 2.0)
	await _click(MOUSE_BUTTON_LEFT)
	await wait_physics_frames(20)
	assert_signal_emit_count(room.director.context, "hit_resolved", 1)
	assert_lt(room.training_dummy.health.current, room.training_dummy.health.maximum)


func test_a_hit_is_seen_and_felt() -> void:
	var sent: Array[Array] = []
	room.feedback.rumble_device_provider = func() -> int: return 0
	room.feedback.rumble_output = func(device: int, weak: float, strong: float, seconds: float) -> void:
		sent.append([device, weak, strong, seconds])
	var capsule: MeshInstance3D = room.training_dummy.get_node("Visual/Body/Lean/Capsule")
	await _place_before(room.training_dummy, 2.0)
	await _click(MOUSE_BUTTON_LEFT)
	var has_flashed: bool = false
	for i: int in 20:
		await wait_physics_frames(1)
		has_flashed = has_flashed or capsule.material_overlay != null
	assert_true(has_flashed, "white flash on the body")
	assert_eq(sent.size(), 1, "one vibration per hit")


func test_debug_builds_can_show_the_hit_shapes() -> void:
	assert_eq(get_tree().get_nodes_in_group(DebugOverlay.HIT_VIEWS).size(), 1)


func test_the_lock_only_knows_real_enemies_and_steers_attacks() -> void:
	room.targeting.toggle_lock(room.player.global_position, room.camera_rig.view_origin(), room.camera_rig.view_forward())
	var target: TargetPoint = room.targeting.locked_target()
	assert_not_null(target)
	if target == null:
		return
	assert_true(target.get_parent() is Enemy)
	var expected: Vector3 = target.global_position - room.player.global_position
	assert_almost_eq(room.input.sample().lock_direction.normalized().dot((expected * Vector3(1, 0, 1)).normalized()), 1.0, 0.01)


func test_a_defeated_levy_comes_back() -> void:
	watch_signals(room.levy)
	_kill(room.levy)
	await wait_physics_frames(5)
	assert_true(room.levy.is_dead())
	await wait_physics_frames(roundi(CombatRoom.LEVY_RETURN_FRAMES) + 5)
	assert_signal_emitted(room.levy, "respawned")
	assert_false(room.levy.is_dead())


func test_death_starts_the_room_again() -> void:
	await _place_before(room.sparring_dummy, 6.0)
	_kill(room.player)
	await wait_physics_frames(roundi(CombatRoom.RESTART_FRAMES) - 10)
	assert_eq(room.player.current_state(), Player.STATE_DEAD, "time to see what happened")
	await wait_physics_frames(20)
	assert_false(room.player.is_dead())
	assert_almost_eq(room.player.global_position.z, 4.0, 0.2, "back at the start")
	assert_eq(room.player.health.current, room.player.health.maximum)


func test_a_fall_does_not_revive_or_kill() -> void:
	room.player.teleport(Transform3D(Basis.IDENTITY, Vector3(0, -20, 0)))
	await wait_physics_frames(5)
	assert_gt(room.player.global_position.y, -1.0)


func _kill(actor: CombatActor) -> void:
	var event := HitEvent.new()
	event.attacker = room.levy if actor == room.player else room.player
	event.defender = actor
	event.request = HitRequest.new()
	event.request.hit = HitData.new()
	event.result = HitResult.new()
	event.result.outcome = HitResult.Outcome.HIT
	event.result.reaction = HitData.Reaction.KNOCKDOWN
	event.result.reaction_frames = 60.0
	event.result.damage = 99999.0
	event.direction = Vector3.FORWARD
	actor.on_hit_received(event)


## The crowd benchmark brings its own enemies. A room that still asked its freed Levy crashed release builds.
func test_an_emptied_room_keeps_running() -> void:
	room.clear_enemies()
	await wait_physics_frames(5)
	assert_eq(room.director.context.actors, [room.player] as Array[CombatActor])
	room.restart()
	await wait_physics_frames(5)
	assert_false(room.player.is_dead())


func test_heavies_at_a_broken_levy_end_in_a_sever() -> void:
	watch_signals(room.director.context)
	room.levy.health.take(150.0)
	await _place_before(room.levy, 2.0)
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_F
		event.keycode = KEY_F
		event.pressed = pressed
		Input.parse_input_event(event)
	await wait_physics_frames(10)
	assert_eq(room.player.current_state(), Player.STATE_SEVER)
	assert_true(room.camera_rig.shot.is_running())
	await wait_physics_frames(100)
	assert_signal_emitted_with_parameters(room.director.context, "severed", [room.player, room.levy])
	assert_true(room.levy.is_dead())
	assert_gt(room.session.defiance.points, 0.0)
	assert_false(room.camera_rig.shot.is_running())


func test_a_room_that_is_not_played_saves_nothing() -> void:
	var before: String = FileAccess.get_md5("user://saves/slot_1.json")
	room.encounters.encounter_completed.emit(&"levies")
	assert_true(room.session.progress.has_completed(&"levies"))
	assert_eq(FileAccess.get_md5("user://saves/slot_1.json"), before)


func _press_space() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_SPACE
		event.keycode = KEY_SPACE
		event.pressed = pressed
		Input.parse_input_event(event)


## O-12 with real key events in the room that is played: falling frames measured first, then pressed early and late.
func test_space_shortly_before_landing_jumps_from_the_ground(before: int = use_parameters([4, 7, 14])) -> void:
	watch_signals(room.player)
	_press_space()
	await wait_physics_frames(2)
	assert_eq(room.player.current_state(), Player.STATE_AIRBORNE)
	while room.player.motor.frames_until_landing(before) == INF:
		await wait_physics_frames(1)
	_press_space()
	await wait_physics_frames(before + 3)
	assert_signal_emit_count(room.player, "jumped", 2)
	assert_signal_emitted_with_parameters(room.player, "jumped", [before > 8])
