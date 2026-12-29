class_name CombatBench extends SubViewport
## A fresh, empty world with one arena. Ticks are driven directly, so thousands fit into one engine frame.
## Must be used inside a physics frame: `await get_tree().physics_frame`, then everything runs without waiting.

const FLOOR_SIZE := Vector3(60.0, 1.0, 60.0)

var kit: CombatKit
var director: CombatDirector
var source: FightIntentSource
var player: CombatActor
## Finished ticks. During a tick this is its 0-based index.
var tick: int = 0
## Whatever else belongs to a tick, such as an encounter.
var before_tick: Callable
## Every contact: {tick, attacker, defender, action, outcome, damage, stagger, reaction, hitstop, ichor,
## attack_class, elapsed, local, defender_local}; local = own frames that passed before this tick.
var hits: Array[Dictionary] = []
## Every started action: {tick, actor, action, local}, local = own frames that passed before it.
var starts: Array[Dictionary] = []
## Actor name -> local frames of every tick.
var frames: Dictionary[StringName, PackedFloat64Array] = {}

var _local: Dictionary[StringName, float] = {}
var _colliders: Array[CollisionObject3D] = []


static func create(parent: Node, parts: CombatKit) -> CombatBench:
	var bench := CombatBench.new()
	bench.kit = parts
	bench.own_world_3d = true
	bench.render_target_update_mode = SubViewport.UPDATE_DISABLED
	bench.director = parts.director()
	bench.add_child(bench.director)
	bench.add_child(PlayerBench._make_floor(FLOOR_SIZE))
	parent.add_child(bench)
	# The bench ticks the director itself.
	bench.director.set_physics_process(false)
	bench.director.context.random.seed = 1
	bench.director.context.hit_resolved.connect(bench._on_hit)
	bench.director.context.action_started.connect(bench._on_action)
	return bench


## The player stands at the origin and looks along -Z. False if the scene cannot be used.
func add_player() -> bool:
	player = kit.player()
	if player == null:
		return false
	source = FightIntentSource.new()
	source.name = "TestIntent"
	source.lock_origin = player
	player.set(&"intent_source", source)
	add_child(source)
	add(player, &"player", Vector3.ZERO, 0.0)
	return true


func add(actor: CombatActor, actor_name: StringName, at: Vector3, yaw: float = PI) -> void:
	actor.name = actor_name
	actor.position = at
	actor.rotation.y = yaw
	add_child(actor)
	director.add_actor(actor)
	adopt(actor, actor_name)


## For actors that somebody else has put into the arena.
func adopt(actor: CombatActor, actor_name: StringName) -> void:
	actor.name = actor_name
	frames[actor_name] = PackedFloat64Array()
	_local[actor_name] = 0.0
	for node: Node in actor.find_children("*", "CollisionObject3D", true, false) + [actor]:
		_colliders.append(node as CollisionObject3D)


## Enemy scene in front of the player, looking at him. Null if the scene cannot be used.
func add_enemy(scene: String, distance: float) -> CombatActor:
	var enemy: CombatActor = kit.enemy(scene)
	if enemy != null:
		add(enemy, StringName(scene), Vector3(0.0, 0.0, -distance))
	return enemy


## Keeps an actor alive through a long measurement.
func make_durable(actor: CombatActor) -> void:
	actor.health.maximum = 1.0e6
	actor.health.refill()


func step(count: int = 1) -> void:
	for _i: int in count:
		if before_tick.is_valid():
			before_tick.call()
		director.tick()
		for actor: CombatActor in director.context.actors:
			var passed: float = actor.local_frames
			frames[actor.name].append(passed)
			_local[actor.name] += passed
		# The engine passes moved colliders to the physics server after every tick; several ticks share a frame here.
		for collider: CollisionObject3D in _colliders:
			if is_instance_valid(collider) and collider.is_inside_tree():
				collider.force_update_transform()
		tick += 1


## Steps until `condition` holds. Returns whether it did.
func step_until(condition: Callable, limit: int) -> bool:
	for _i: int in limit:
		if condition.call():
			return true
		step()
	return condition.call()


func hits_on(actor_name: StringName) -> Array[Dictionary]:
	return hits.filter(func(hit: Dictionary) -> bool: return hit.defender == actor_name)


func starts_of(actor_name: StringName) -> Array[Dictionary]:
	return starts.filter(func(start: Dictionary) -> bool: return start.actor == actor_name)


func local_time(actor_name: StringName) -> float:
	return _local[actor_name]


func _on_hit(event: HitEvent) -> void:
	hits.append({
		tick = tick, attacker = event.attacker.name, defender = event.defender.name, action = event.action.id,
		outcome = event.result.outcome, damage = event.result.damage, stagger = event.result.stagger,
		reaction = event.result.reaction, hitstop = event.result.hitstop_frames, ichor = event.result.ichor,
		attack_class = event.request.hit.attack_class, elapsed = event.attacker.runner.elapsed,
		local = _local.get(event.attacker.name, 0.0), defender_local = _local.get(event.defender.name, 0.0),
	})


func _on_action(actor: CombatActor, action: ActionData) -> void:
	starts.append({tick = tick, actor = actor.name, action = action.id, local = _local.get(actor.name, 0.0)})
