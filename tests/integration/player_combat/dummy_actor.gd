class_name DummyActor extends CombatActor
## Smallest possible opponent: stands, falls, can be launched and severed.

var is_broken_now: bool = false
var sever_calls: Array[String] = []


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


func is_broken() -> bool:
	return is_broken_now


func begin_sever(_by: CombatActor) -> void:
	sever_calls.append("begin")


func end_sever(_by: CombatActor, is_completed: bool) -> void:
	sever_calls.append("end %s" % is_completed)
	if is_completed:
		health.take(health.current)


func _react(event: HitEvent) -> void:
	if event.result.reaction == HitData.Reaction.LAUNCH:
		motor.launch(event.request.hit.launch_height_m)


func _die(_event: HitEvent) -> void:
	pass
