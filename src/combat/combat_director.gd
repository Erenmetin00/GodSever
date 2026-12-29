class_name CombatDirector extends Node
## Drives all actors of an arena in a fixed order (Technical Architecture 6.3).
## All contacts of a tick are resolved from the same snapshot, so node order never decides who wins.

## Overlapping bodies separate at most this fast, metres per frame.
const MAX_PUSH_M: float = 0.08

@export var defense_config: DefenseConfig

var context := CombatContext.new()


func add_actor(actor: CombatActor) -> void:
	if actor in context.actors:
		return
	actor.context = context
	context.actors.append(actor)
	actor.tree_exiting.connect(remove_actor.bind(actor), CONNECT_ONE_SHOT)
	context.actor_added.emit(actor)


func remove_actor(actor: CombatActor) -> void:
	if actor not in context.actors:
		return
	context.actors.erase(actor)
	context.tokens.release(actor)
	# Bound callables compare equal, so an actor that comes back is not connected twice.
	if actor.tree_exiting.is_connected(remove_actor.bind(actor)):
		actor.tree_exiting.disconnect(remove_actor.bind(actor))
	actor.context = null
	context.actor_removed.emit(actor)


func _physics_process(_delta: float) -> void:
	tick()


func tick() -> void:
	# A copy, because an actor may leave the arena while the tick runs.
	var actors: Array[CombatActor] = context.actors.duplicate()
	for actor: CombatActor in actors:
		actor.tick_clock()
	for actor: CombatActor in actors:
		actor.decide()
	for actor: CombatActor in actors:
		actor.move()
	_separate(actors)
	var events: Array[HitEvent] = []
	for actor: CombatActor in actors:
		actor.collect_hits(events)
	_resolve(events)
	for event: HitEvent in events:
		_apply(event)


func _resolve(events: Array[HitEvent]) -> void:
	for event: HitEvent in events:
		event.attacker.fill_request(event.request)
		event.result = HitResolver.resolve(event.request, event.defender.defence_against(event), defense_config)


func _apply(event: HitEvent) -> void:
	var result: HitResult = event.result
	if result.outcome == HitResult.Outcome.IGNORED or event.defender.is_dead():
		return
	event.attacker.on_hit_dealt(event)
	event.defender.on_hit_received(event)
	# Takes effect from the next tick on.
	var hitstop: float = result.hitstop_frames * context.hitstop_scale
	event.attacker.clock.add_hitstop(hitstop)
	event.defender.clock.add_hitstop(hitstop)
	if result.attacker_slow_frames > 0.0:
		event.attacker.clock.add_timed_slow(&"perfect_dodge", result.attacker_slow, result.attacker_slow_frames)
	context.hit_resolved.emit(event)


func _separate(actors: Array[CombatActor]) -> void:
	for i: int in actors.size():
		for j: int in range(i + 1, actors.size()):
			_push_apart(actors[i], actors[j])


func _push_apart(a: CombatActor, b: CombatActor) -> void:
	var weight: float = a.push_weight + b.push_weight
	if weight <= 0.0 or not a.is_solid() or not b.is_solid():
		return
	var gap: Vector3 = b.global_position - a.global_position
	# Standing on or flying over someone is no overlap.
	if absf(gap.y) > 1.5:
		return
	gap.y = 0.0
	var overlap: float = a.body_radius_m + b.body_radius_m - gap.length()
	if overlap <= 0.0:
		return
	var away: Vector3 = gap.normalized() if gap.length() > 0.001 else -a.global_basis.z
	var push: Vector3 = away * minf(overlap, MAX_PUSH_M * CombatClock.frames_per_tick())
	a.motor.nudge(-push * a.push_weight / weight)
	b.motor.nudge(push * b.push_weight / weight)
