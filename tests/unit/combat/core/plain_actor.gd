class_name PlainActor extends CombatActor
## Smallest actor: components only, no behaviour.

var reactions: Array[HitData.Reaction] = []


static func create(actor_team: Team, max_health: float, max_poise: float = 0.0) -> PlainActor:
	var actor := PlainActor.new()
	actor.team = actor_team
	var parts: Dictionary[String, Node] = {
		"CombatClock": CombatClock.new(), "Motor": Motor.new(), "ActionRunner": ActionRunner.new(),
		"HitScanner": HitScanner.new(), "DefenseComponent": DefenseComponent.new(),
		"HealthComponent": HealthComponent.new(),
	}
	(parts["DefenseComponent"] as DefenseComponent).config = load("res://data/combat/defense_config.tres")
	(parts["HealthComponent"] as HealthComponent).maximum = max_health
	if max_poise > 0.0:
		var poise_part := PoiseComponent.new()
		poise_part.maximum = max_poise
		parts["PoiseComponent"] = poise_part
	for part_name: String in parts:
		parts[part_name].name = part_name
		actor.add_child(parts[part_name])
	return actor


func decide() -> void:
	pass


func move() -> void:
	pass


func _react(event: HitEvent) -> void:
	reactions.append(event.result.reaction)


func _die(_event: HitEvent) -> void:
	pass
