class_name MixedScenario extends FightScenario
## The same player in a whole encounter: Levies, Lancers and Shieldbearers who arrive in waves, take turns and die.

const ENCOUNTER := "res://data/encounters/encounter_lance_and_shield.tres"
const DRIVER := EncounterDriver.SCRIPT


static func exists() -> bool:
	return ResourceLoader.exists(ENCOUNTER) and ResourceLoader.exists(DRIVER)


## As lively as the duel, and with several enemies on both sides of the hits.
func is_good(events: PackedStringArray) -> bool:
	var outcomes: Dictionary[String, bool] = {}
	var hit: Dictionary[String, bool] = {}
	var hitting: Dictionary[String, bool] = {}
	var own: int = 0
	for event: String in events:
		var parts: PackedStringArray = event.split(" ")
		var both: PackedStringArray = parts[1].split(">")
		outcomes[parts[3]] = true
		if both[0] == "player":
			own += 1
			hit[both[1]] = true
		else:
			hitting[both[0]] = true
	return events.size() >= 15 and own >= 8 and outcomes.size() >= 2 and hit.size() >= 4 and hitting.size() >= 2


func _arena() -> CombatBench:
	var bench: CombatBench = CombatBench.create(parent, kit)
	if not bench.add_player():
		bench.free()
		return null
	bench.make_durable(bench.player)
	var encounter: Node3D = EncounterDriver.add(bench, ENCOUNTER)
	await parent.get_tree().physics_frame
	await parent.get_tree().physics_frame
	encounter.call(&"start")
	return bench


## The nearest one that still stands.
func _target(bench: CombatBench) -> Node3D:
	var nearest: CombatActor = null
	var shortest: float = INF
	for enemy: CombatActor in bench.director.context.opponents_of(bench.player):
		var distance: float = enemy.global_position.distance_squared_to(bench.player.global_position)
		if not enemy.is_dead() and distance < shortest:
			nearest = enemy
			shortest = distance
	return nearest


func _hand_over(bench: CombatBench) -> void:
	bench.get_node(^"Encounter").set_physics_process(true)
