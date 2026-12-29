class_name FightScenario extends RefCounted
## About 20 s of a lively player against a Levy: recorded once, then replayed in fresh worlds.
## Judged by events, not positions (QA Strategy 5).

const SECONDS: int = 20
const LEVY := &"levy"
const START_DISTANCE: float = 4.0
const VISUAL := "Visual"

var kit: CombatKit
var parent: Node
## One entry per tick, see FightIntentSource.
var recording: Array[Array] = []


func _init(test: Node, parts: CombatKit) -> void:
	parent = test
	kit = parts


static func tick_count() -> int:
	return SECONDS * Engine.physics_ticks_per_second


## Plays by itself and keeps what it pressed. Returns the events, empty if a scene is missing.
func record(player_seed: int) -> PackedStringArray:
	var bench: CombatBench = await _arena()
	if bench == null:
		return []
	var random := RandomNumberGenerator.new()
	random.seed = player_seed
	bench.source.lock_target = bench.get_node(NodePath(LEVY)) as Node3D
	var next_press: int = 0
	var guard_until: int = -1
	for tick: int in tick_count():
		if tick == guard_until:
			bench.source.release(InputActions.GUARD)
		if tick >= next_press:
			next_press = tick + random.randi_range(6, 24)
			if _press_something(bench.source, random):
				guard_until = tick + random.randi_range(6, 20)
				next_press = guard_until + 4
		# Toward the enemy, sometimes sideways.
		var way: Vector3 = bench.source._lock_direction()
		bench.source.move_world = way if next_press % 5 > 0 else way.rotated(Vector3.UP, PI / 2.0)
		bench.step()
	recording = bench.source.recording
	return _finish(bench)


## `prepare` may change the finished arena before the first tick, `midway` after a quarter of the fight.
func replay(prepare: Callable = Callable(), midway: Callable = Callable()) -> PackedStringArray:
	var bench: CombatBench = await _arena()
	if bench == null:
		return []
	bench.source.replay(recording)
	if prepare.is_valid():
		prepare.call(bench)
	bench.step(tick_count() / 4)
	if midway.is_valid():
		midway.call(bench)
	bench.step(tick_count() - tick_count() / 4)
	return _finish(bench)


## The same recording, but the engine calls the director once per physics frame, as in the game.
func replay_by_engine() -> PackedStringArray:
	var bench: CombatBench = await _arena()
	if bench == null:
		return []
	bench.source.replay(recording)
	var counter: TickHook = TickHook.create(TickHook.AFTER_ACTORS, func() -> void: bench.tick += 1)
	bench.add_child(counter)
	bench.director.set_physics_process(true)
	while bench.tick < tick_count():
		await parent.get_tree().physics_frame
	return _finish(bench)


## Removes everything that only shows something. Returns how many nodes were removed.
static func remove_visuals(bench: CombatBench) -> int:
	var visuals: Array[Node] = bench.find_children(VISUAL, "", true, false)
	for visual: Node in visuals:
		visual.free()
	return visuals.size()


## Fights in which little happens prove little: contacts in both directions and several outcomes.
static func is_lively(events: PackedStringArray) -> bool:
	var text: String = "\n".join(events)
	var outcomes: int = 0
	for outcome: String in HitResult.Outcome.keys():
		outcomes += 1 if text.contains(" %s " % outcome) else 0
	return events.size() >= 15 and text.count(" player>") >= 8 and text.count(" levy>") >= 2 and outcomes >= 2


static func hash_of(events: PackedStringArray) -> String:
	return "\n".join(events).sha256_text().left(16)


## First difference between two runs, for the message of a failed test.
static func difference(expected: PackedStringArray, actual: PackedStringArray) -> String:
	for i: int in maxi(expected.size(), actual.size()):
		var left: String = expected[i] if i < expected.size() else "nothing"
		var right: String = actual[i] if i < actual.size() else "nothing"
		if left != right:
			return "event %d: '%s' became '%s'" % [i, left, right]
	return "none"


## Returns true if a guard was started that has to be released later.
func _press_something(source: FightIntentSource, random: RandomNumberGenerator) -> bool:
	var roll: float = random.randf()
	if roll < 0.55:
		source.tap(InputActions.LIGHT)
	elif roll < 0.65:
		source.tap(InputActions.HEAVY)
	elif roll < 0.72:
		source.tap(InputActions.HEAVY, BufferedInput.Direction.BACK)
	elif roll < 0.82:
		source.tap(InputActions.DASH)
	elif roll < 0.88:
		source.tap(InputActions.JUMP)
	else:
		source.hold(InputActions.GUARD)
		return true
	return false


func _arena() -> CombatBench:
	var bench: CombatBench = CombatBench.create(parent, kit)
	if not bench.add_player() or bench.add_enemy(String(LEVY), START_DISTANCE) == null:
		bench.free()
		return null
	# The physics server learns about new bodies in the next step.
	await parent.get_tree().physics_frame
	await parent.get_tree().physics_frame
	# Nobody may die, otherwise most of the recording would hit nothing.
	bench.make_durable(bench.player)
	bench.make_durable(bench.get_node(NodePath(LEVY)) as CombatActor)
	return bench


func _finish(bench: CombatBench) -> PackedStringArray:
	var events := PackedStringArray()
	for hit: Dictionary in bench.hits:
		# Damage bit by bit, because "almost the same" is not the same.
		events.append("%d %s>%s %s %s %s" % [hit.tick, hit.attacker, hit.defender, hit.action,
			DefenceMatrix.outcome_name(hit.outcome), InputRecorder.encode_float(hit.damage)])
	bench.free()
	return events
