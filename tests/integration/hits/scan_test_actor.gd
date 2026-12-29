class_name ScanTestActor extends CombatActor
## Smallest possible actor: stands still, never decides anything.


static func create(actor_team: Team, radius: float = 0.35, height: float = 1.85) -> ScanTestActor:
	var actor := ScanTestActor.new()
	actor.team = actor_team
	actor.collision_layer = 0
	actor.collision_mask = 0
	_add(actor, CombatClock.new(), "CombatClock")
	_add(actor, Motor.new(), "Motor")
	_add(actor, ActionRunner.new(), "ActionRunner")
	_add(actor, HitScanner.new(), "HitScanner")
	_add(actor, DefenseComponent.new(), "DefenseComponent")
	var health_node := HealthComponent.new()
	health_node.maximum = 1000.0
	_add(actor, health_node, "HealthComponent")
	_add(actor, Node3D.new(), "Visual")
	_add(actor, _hurtbox(radius, height), "Hurtbox")
	actor.get_node("Hurtbox").owner = actor
	return actor


static func _add(actor: Node, child: Node, child_name: String) -> void:
	child.name = child_name
	actor.add_child(child)


static func _hurtbox(radius: float, height: float) -> Area3D:
	var area := Area3D.new()
	area.collision_layer = HURTBOX_LAYER
	area.collision_mask = 0
	area.monitoring = false
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = height
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = height * 0.5
	area.add_child(collision)
	return area


func decide() -> void:
	pass


func move() -> void:
	pass


func _react(_event: HitEvent) -> void:
	pass


func _die(_event: HitEvent) -> void:
	pass
