class_name PlayerBench extends Node3D
## Puts one player into a small world and records it tick by tick.
## Members of the player are called by name so that a reference fake can be measured too.

const FLOOR_THICKNESS: float = 1.0
const MAX_SETTLE_TICKS: int = 400

var body: CharacterBody3D
var source: ScriptedIntentSource
var samples: Array[MotionSample] = []
## Dictionaries {tick, name, air}, tick = index of the sample taken at the end of that tick.
var events: Array[Dictionary] = []

var _script: Callable
var _ticks_left: int = 0


func setup(player: CharacterBody3D, floor_size: Vector3 = Vector3(400.0, FLOOR_THICKNESS, 400.0)) -> void:
	add_child(TickHook.create(TickHook.BEFORE_ACTORS, _before_actors))
	add_child(TickHook.create(TickHook.AFTER_ACTORS, _after_actors))
	add_child(_make_floor(floor_size))
	body = player
	source = ScriptedIntentSource.new()
	add_child(source)
	body.set(&"intent_source", source)
	# Dropped from above, so the test does not depend on where the player's origin is.
	body.position = Vector3(0.0, 1.5, 0.0)
	body.connect(&"jumped", func(air: bool) -> void: _log(&"jumped", air))
	body.connect(&"landed", func() -> void: _log(&"landed", false))
	body.connect(&"dash_started", func(air: bool) -> void: _log(&"dash_started", air))
	body.connect(&"dash_ended", func() -> void: _log(&"dash_ended", false))
	add_child(body)


func settle() -> bool:
	for _i: int in MAX_SETTLE_TICKS:
		await run(1)
		if samples[-1].on_floor:
			await run(MotionMath.ticks(6.0))
			forget()
			return true
	return false


## Changes the tick rate between two frames. A tick that is already running keeps the old
## delta, so without the wait the next run would start with one tick of the wrong length.
static func set_tick_rate(tree: SceneTree, rate: int) -> void:
	Engine.physics_ticks_per_second = rate
	await tree.process_frame


## Runs `tick_count` ticks. `script` receives the index of the tick about to run.
func run(tick_count: int, script: Callable = Callable()) -> void:
	_script = script
	_ticks_left = tick_count
	# Resuming from the tree's signal, not from a node, lets the test free this bench.
	while _ticks_left > 0:
		await get_tree().physics_frame


func forget() -> void:
	samples.clear()
	events.clear()


func heights(first: int, last: int) -> PackedFloat64Array:
	var result := PackedFloat64Array()
	for i: int in range(first, last + 1):
		result.append(samples[i].position.y)
	return result


## Tick of the first matching event at or after `from_tick`, or -1.
func event_tick(event: StringName, from_tick: int = 0) -> int:
	for entry: Dictionary in events:
		if entry.name == event and entry.tick >= from_tick:
			return entry.tick
	return -1


func count_events(event: StringName, air: bool) -> int:
	return events.filter(func(e: Dictionary) -> bool: return e.name == event and e.air == air).size()


func _log(event: StringName, air: bool) -> void:
	events.append({tick = samples.size(), name = event, air = air})


func _before_actors() -> void:
	if _ticks_left > 0 and _script.is_valid():
		_script.call(samples.size())


func _after_actors() -> void:
	if _ticks_left <= 0:
		return
	samples.append(MotionSample.take(body))
	_ticks_left -= 1


static func _make_floor(size: Vector3) -> StaticBody3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	ground.position.y = -size.y * 0.5
	ground.add_child(collision)
	return ground
