extends GutTest
## Lead's integration tests: things no single subsystem could see alone.

const PLAYER: String = "res://scenes/player/player.tscn"
const CAMERA: String = "res://scenes/camera/camera_rig.tscn"

var source: ScriptedIntentSource
var player: Player


func before_each() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	source = ScriptedIntentSource.new()
	add_child_autofree(source)
	player = (load(PLAYER) as PackedScene).instantiate() as Player
	player.intent_source = source
	add_child_autofree(player)
	await wait_physics_frames(5)


func after_each() -> void:
	Engine.time_scale = 1.0


func _box(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 0b10001
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	add_child_autofree(body)


func test_half_game_speed_halves_the_distance_per_tick() -> void:
	source.move = Vector2(0, 1)
	await wait_physics_frames(20)
	Engine.time_scale = 0.5
	await wait_physics_frames(2)
	var from: float = player.global_position.z
	var first_tick: int = Engine.get_physics_frames()
	await wait_physics_frames(30)
	var seconds: float = (Engine.get_physics_frames() - first_tick) / 60.0
	var moved: float = from - player.global_position.z
	assert_almost_eq(moved, 6.5 * 0.5 * seconds, 0.005)


func test_camera_height_does_not_jolt_on_a_step() -> void:
	var rig := (load(CAMERA) as PackedScene).instantiate() as CameraRig
	rig.target = player
	add_child_autofree(rig)
	rig.set_process(false)
	_box(Vector3(0, 0.15, -18), Vector3(6, 0.3, 30))
	rig.snap()
	source.move = Vector2(0, 1)
	var before: float = rig.pivot_position().y
	var largest: float = 0.0
	for i: int in 70:
		await wait_physics_frames(1)
		rig.update_rig(1.0 / 60.0)
		largest = maxf(largest, absf(rig.pivot_position().y - before))
		before = rig.pivot_position().y
	assert_gt(player.global_position.y, 0.28, "the player climbed the step")
	assert_almost_eq(rig.pivot_position().y, player.global_position.y + rig.config.pivot_height_m, 0.02)
	assert_lt(largest, 0.10)
