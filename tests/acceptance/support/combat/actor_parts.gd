class_name ActorParts extends RefCounted
## Gives an actor built in code the nodes of the contract (Phase 2 plan, Contracts).

const RADIUS_M: float = 0.35
const HEIGHT_M: float = 1.85


static func equip(actor: CombatActor, kit: CombatKit, health: float) -> void:
	var life := HealthComponent.new()
	life.maximum = health
	var parts: Dictionary[String, Node] = {
		CombatClock = CombatClock.new(), Motor = Motor.new(), ActionRunner = ActionRunner.new(),
		HitScanner = kit.scanner(), DefenseComponent = kit.defense(), HealthComponent = life,
		Visual = Node3D.new(), Collision = _shape(), Hurtbox = _hurtbox(),
	}
	for part_name: String in parts:
		parts[part_name].name = part_name
		actor.add_child(parts[part_name])
	(parts["Hurtbox"] as Node).owner = actor
	# As in the real scenes: only the world blocks, CombatDirector keeps bodies apart.
	actor.collision_layer = 2
	actor.collision_mask = 1


static func _hurtbox() -> Area3D:
	var area := Area3D.new()
	area.collision_layer = CombatActor.HURTBOX_LAYER
	area.collision_mask = 0
	area.monitoring = false
	area.add_child(_shape())
	return area


static func _shape() -> CollisionShape3D:
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS_M
	capsule.height = HEIGHT_M
	var node := CollisionShape3D.new()
	node.shape = capsule
	node.position.y = HEIGHT_M * 0.5
	return node
