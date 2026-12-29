extends GutTest
## The ring of the playable room.

const ROOM: String = "res://scenes/test/combat_room.tscn"

var room: CombatRoom
var _mouse_mode: Input.MouseMode


func before_each() -> void:
	_mouse_mode = Input.mouse_mode
	room = (load(ROOM) as PackedScene).instantiate() as CombatRoom
	add_child_autofree(room)
	await wait_physics_frames(5)


func after_each() -> void:
	Input.mouse_mode = _mouse_mode


func _enter_ring() -> void:
	room.player.teleport(Transform3D(Basis.IDENTITY, room.encounters.global_position))
	await wait_physics_frames(3)


func _defeat_everyone() -> void:
	for i: int in 3000:
		if not room.encounters.is_running():
			return
		for enemy: Enemy in room.encounters.current().alive():
			enemy.health.take(10000.0)
		await wait_physics_frames(1)


func test_nothing_happens_outside_the_ring() -> void:
	await wait_physics_frames(30)
	assert_false(room.encounters.is_running())
	assert_eq(room.director.context.actors.size(), 4)


func test_the_ring_starts_one_encounter_after_the_other() -> void:
	watch_signals(room.encounters)
	for id: StringName in [&"levies", &"shield_wall", &"lance_and_shield"] as Array[StringName]:
		await _enter_ring()
		assert_true(room.encounters.is_running(), id)
		assert_eq(StringName(room.encounters.current().name), id)
		await _defeat_everyone()
		assert_signal_emitted_with_parameters(room.encounters, "encounter_completed", [id])
		await wait_physics_frames(5)
		assert_false(room.encounters.is_running(), "he has to leave the ring first")
		room.player.teleport(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 4.0)))
		await wait_physics_frames(3)


func test_a_restart_brings_the_same_encounter_back() -> void:
	await _enter_ring()
	await wait_physics_frames(120)
	assert_gt(room.encounters.current().alive().size(), 0)
	room.restart()
	assert_false(room.encounters.is_running())
	assert_eq(room.director.context.actors.size(), 4)
	await wait_physics_frames(3)
	await _enter_ring()
	assert_eq(StringName(room.encounters.current().name), &"levies")
	assert_true(room.encounters.is_running())
