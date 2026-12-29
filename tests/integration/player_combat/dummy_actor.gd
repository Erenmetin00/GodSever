class_name DummyActor extends CombatActor
## Smallest possible opponent: stands, falls, can be launched and severed.

var is_broken_now: bool = false
var sever_calls: Array[String] = []
## Broken, but does not let itself be taken.
var refuses_sever: bool = false

var _severed_by: CombatActor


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


func is_severed_by(by: CombatActor) -> bool:
	return is_same(_severed_by, by)


func begin_sever(by: CombatActor) -> void:
	sever_calls.append("begin")
	if not refuses_sever:
		_severed_by = by


## Lets itself go without the attacker's help.
func break_free() -> void:
	_severed_by = null


func end_sever(_by: CombatActor, is_completed: bool) -> void:
	_severed_by = null
	sever_calls.append("end %s" % is_completed)
	if is_completed:
		health.take(health.current)


func _react(event: HitEvent) -> void:
	if event.result.reaction == HitData.Reaction.LAUNCH:
		motor.launch(event.request.hit.launch_height_m)


func _die(_event: HitEvent) -> void:
	pass
