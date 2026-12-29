class_name MovementTestCase extends GutTest
## Shared arena for movement tests. One step() lets exactly one physics tick run.

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const RATES: Array[int] = [60, 120]
const TOLERANCE := 0.02
## World and camera blocker.
const WORLD_LAYERS := 0b10001

var player: Player
var source: ScriptedIntentSource

var _saved_ticks: int


func before_all() -> void:
	_saved_ticks = Engine.physics_ticks_per_second


func after_each() -> void:
	Engine.physics_ticks_per_second = _saved_ticks


func after_all() -> void:
	Engine.physics_ticks_per_second = _saved_ticks


func step(ticks: int = 1) -> void:
	for i: int in ticks:
		# Emitted before the nodes of the tick are processed.
		await get_tree().physics_frame


## Authored frames to ticks at the current rate.
func step_frames(frames: float) -> void:
	await step(roundi(frames * CombatClock.ticks_per_frame()))


func use_rate(hz: int) -> void:
	Engine.physics_ticks_per_second = hz
	await step(3)


func add_box(size: Vector3, center: Vector3, rotation_deg: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = WORLD_LAYERS
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	body.position = center
	body.rotation_degrees = rotation_deg
	add_child_autofree(body)
	return body


func add_floor() -> void:
	add_box(Vector3(200.0, 1.0, 200.0), Vector3(0.0, -0.5, 0.0))


func spawn(at: Vector3 = Vector3.ZERO, settle_ticks: int = 5) -> void:
	player = PLAYER_SCENE.instantiate()
	source = ScriptedIntentSource.new()
	player.add_child(source)
	player.position = at
	add_child_autofree(player)
	watch_signals(player)
	await step(settle_ticks)


func setup_flat(hz: int) -> void:
	await use_rate(hz)
	add_floor()
	await spawn()


## Holds forward until full speed.
func start_running() -> void:
	source.move = Vector2(0.0, 1.0)
	await step_frames(10.0)


func ground_speed() -> float:
	return Vector2(player.velocity.x, player.velocity.z).length()


func assert_design(measured: float, designed: float, what: String) -> void:
	gut.p("MEASURED %s @%d Hz: %.4f (design %.4f, %+.2f%%)" % [
		what, Engine.physics_ticks_per_second, measured, designed, (measured / designed - 1.0) * 100.0])
	assert_between(measured, designed * (1.0 - TOLERANCE), designed * (1.0 + TOLERANCE), what)
