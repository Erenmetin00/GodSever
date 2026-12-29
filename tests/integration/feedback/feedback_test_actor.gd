extends CombatActor
## Smallest actor that can receive feedback. Actions are requested from outside.

@warning_ignore_start("unused_signal")
signal jumped(is_air_jump: bool)
signal landed
signal dash_started(is_air_dash: bool)
signal state_changed(previous: StringName, current: StringName)
signal charge_level_reached(level: int)
signal sever_started(victim: CombatActor)
signal sever_ended(completed: bool)
@warning_ignore_restore("unused_signal")

var reacted: int = 0


static func make(side: Team, has_view: bool = true) -> CombatActor:
	var actor: CombatActor = (load("res://tests/integration/feedback/feedback_test_actor.gd") as GDScript).new()
	actor.team = side
	for part: Array in [["CombatClock", CombatClock], ["Motor", Motor], ["ActionRunner", ActionRunner],
			["HitScanner", HitScanner], ["DefenseComponent", DefenseComponent], ["HealthComponent", HealthComponent]]:
		var node: Node = (part[1] as GDScript).new()
		node.name = part[0]
		actor.add_child(node)
	(actor.get_node("HealthComponent") as HealthComponent).maximum = 1000.0
	if has_view:
		actor.add_child(_make_visual())
	return actor


static func _make_visual() -> Node3D:
	var visual := Node3D.new()
	visual.name = "Visual"
	for part: String in ["Body", "Weapon"]:
		var mesh := MeshInstance3D.new()
		mesh.name = part
		mesh.mesh = CapsuleMesh.new()
		mesh.position.y = 0.925
		visual.add_child(mesh)
	var view := ActorBodyView.new()
	view.name = "BodyView"
	view.body_path = ^"../Body"
	view.config = load("res://data/combat/feedback/body_motion.tres")
	visual.add_child(view)
	return visual


func decide() -> void:
	runner.finish_if_complete()


func move() -> void:
	if local_frames > 0.0:
		runner.advance(local_frames)


func _react(_event: HitEvent) -> void:
	reacted += 1


func _die(_event: HitEvent) -> void:
	pass
