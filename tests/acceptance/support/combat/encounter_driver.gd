class_name EncounterDriver extends RefCounted
## Puts an encounter into a CombatBench and drives it from there, before the director, once per tick.

const SCRIPT := "res://src/world/encounter.gd"


## The arriving enemies are called enemy_1, enemy_2 and so on.
static func add(bench: CombatBench, data: String) -> Node3D:
	var encounter: Node3D = (load(SCRIPT) as GDScript).new()
	encounter.name = "Encounter"
	encounter.set(&"data", load(data))
	bench.add_child(encounter)
	# Before the director, also when the engine calls both.
	encounter.process_physics_priority = bench.director.process_physics_priority - 1
	encounter.set_physics_process(false)
	encounter.call(&"prepare", bench.director)
	var count: Array[int] = [0]
	encounter.connect(&"enemy_arrived", func(enemy: CombatActor) -> void:
		count[0] += 1
		bench.adopt(enemy, StringName("enemy_%d" % count[0])))
	bench.before_tick = func() -> void:
		if not encounter.is_physics_processing():
			encounter.call(&"_physics_process", 1.0 / Engine.physics_ticks_per_second)
	return encounter
