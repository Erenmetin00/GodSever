class_name DummyActor extends CombatActor
## Smallest possible opponent: stands, falls and can be launched.


static func create(config: MovementConfig) -> DummyActor:
	var dummy := DummyActor.new()
	dummy.collision_layer = 4
	dummy.collision_mask = 1
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.85
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 0.925
	dummy.add_child(collision)
	var parts: Dictionary[String, Node] = {
		"CombatClock": CombatClock.new(), "Motor": Motor.new(), "ActionRunner": ActionRunner.new(),
		"HitScanner": HitScanner.new(), "DefenseComponent": DefenseComponent.new(),
		"HealthComponent": HealthComponent.new(),
	}
	for part_name: String in parts:
		parts[part_name].name = part_name
		dummy.add_child(parts[part_name])
	(parts["HealthComponent"] as HealthComponent).maximum = 100000.0
	(parts["Motor"] as Motor).setup(dummy, config)
	return dummy


func decide() -> void:
	pass


func move() -> void:
	if local_frames > 0.0:
		motor.fly(Vector3.ZERO, local_frames)


func _react(event: HitEvent) -> void:
	if event.result.reaction == HitData.Reaction.LAUNCH:
		motor.launch(event.request.hit.launch_height_m)


func _die(_event: HitEvent) -> void:
	pass
