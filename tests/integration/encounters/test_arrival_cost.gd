extends EncounterTestCase
## K-26. Prints what it costs to bring one enemy into a fight, created on the spot and prepared before.

const ROUNDS: int = 60
const KINDS: Array[String] = ["levy", "shieldbearer", "lancer"]


func _median(values: PackedFloat64Array) -> float:
	values.sort()
	return values[values.size() / 2]


func test_a_prepared_enemy_costs_less_than_a_new_one(kind: String = use_parameters(KINDS)) -> void:
	await setup("levies")
	var scene: PackedScene = load("res://scenes/enemies/%s.tscn" % kind)
	var pool := EncounterPool.new(encounter)
	pool.prepare(scene)
	var fresh := PackedFloat64Array()
	var prepared := PackedFloat64Array()
	for i: int in ROUNDS:
		await step()
		var at := Transform3D(Basis.IDENTITY, Vector3(5.0, 0.0, 0.0))
		var began: int = Time.get_ticks_usec()
		var created: Enemy = scene.instantiate()
		created.transform = at
		encounter.add_child(created)
		director.add_actor(created)
		fresh.append((Time.get_ticks_usec() - began) / 1000.0)
		await step(2)
		created.free()
		await step()
		began = Time.get_ticks_usec()
		var rested: Enemy = pool.take(scene, at)
		director.add_actor(rested)
		prepared.append((Time.get_ticks_usec() - began) / 1000.0)
		await step(2)
		pool.give_back(rested)
	pool.free_resting()
	var before: float = _median(fresh)
	var after: float = _median(prepared)
	gut.p("ARRIVAL %s: new median %.3f ms max %.3f, prepared median %.3f ms max %.3f" % [
		kind, before, fresh[-1], after, prepared[-1]])
	assert_lt(after, before)


## The same with everything that listens in the playable room: sounds, telegraph views, body flashes.
func test_with_the_feedback_of_the_playable_room() -> void:
	var mouse: Input.MouseMode = Input.mouse_mode
	var room: CombatRoom = (load("res://scenes/test/combat_room.tscn") as PackedScene).instantiate()
	add_child_autofree(room)
	room.clear_enemies()
	await step(5)
	var scene: PackedScene = load("res://scenes/enemies/levy.tscn")
	var pool := EncounterPool.new(room)
	pool.prepare(scene)
	var fresh := PackedFloat64Array()
	var prepared := PackedFloat64Array()
	var at := Transform3D(Basis.IDENTITY, Vector3(8.0, 0.0, 0.0))
	for i: int in ROUNDS:
		await step()
		var began: int = Time.get_ticks_usec()
		var created: Enemy = scene.instantiate()
		created.transform = at
		room.add_child(created)
		room.director.add_actor(created)
		fresh.append((Time.get_ticks_usec() - began) / 1000.0)
		await step(2)
		created.free()
		await step()
		began = Time.get_ticks_usec()
		var rested: Enemy = pool.take(scene, at)
		room.director.add_actor(rested)
		prepared.append((Time.get_ticks_usec() - began) / 1000.0)
		await step(2)
		pool.give_back(rested)
	pool.free_resting()
	Input.mouse_mode = mouse
	var before: float = _median(fresh)
	var after: float = _median(prepared)
	gut.p("ARRIVAL levy in the combat room: new median %.3f ms max %.3f, prepared median %.3f ms max %.3f" % [
		before, fresh[-1], after, prepared[-1]])
	assert_lt(after, before)
