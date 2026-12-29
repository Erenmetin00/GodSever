class_name FakeOpponent extends CombatActor
## Stands where it is put and cannot be found by hit queries. Replaces the player in enemy tests.


func _init() -> void:
	team = Team.PLAYER
	push_weight = 0.0
	_add(CombatClock.new(), "CombatClock")
	_add(Motor.new(), "Motor")
	_add(ActionRunner.new(), "ActionRunner")
	_add(HitScanner.new(), "HitScanner")
	_add(DefenseComponent.new(), "DefenseComponent")
	var vitality := HealthComponent.new()
	vitality.maximum = 1000.0
	_add(vitality, "HealthComponent")


func _add(node: Node, node_name: String) -> void:
	node.name = node_name
	add_child(node)


func decide() -> void:
	pass


func move() -> void:
	pass


func _react(_event: HitEvent) -> void:
	pass


func _die(_event: HitEvent) -> void:
	pass
