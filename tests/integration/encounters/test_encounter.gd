extends EncounterTestCase


## Kills everyone who has arrived until the encounter is over.
func _fight(limit: int = 3000) -> int:
	return await ticks_until(func() -> bool:
		for enemy: Enemy in encounter.alive():
			kill(enemy)
		return encounter.phase() == Encounter.Phase.COMPLETED, limit)


func test_waves_come_in_order_and_end(id: String = use_parameters(["levies", "shield_wall", "lance_and_shield"])) -> void:
	await setup(id)
	encounter.prepare(director)
	watch_signals(encounter)
	encounter.start()
	assert_gt(await _fight(), 0)
	assert_signal_emit_count(encounter, "started", 1)
	assert_signal_emit_count(encounter, "wave_started", encounter.data.waves.size())
	assert_signal_emit_count(encounter, "enemy_arrived", encounter.data.enemy_count())
	assert_signal_emit_count(encounter, "completed", 1)
	assert_eq(get_signal_parameters(encounter, "wave_started"), [encounter.data.waves.size()])
	await step(120)
	assert_eq(director.context.actors.size(), 1, "bodies are cleared away")
	assert_signal_emit_count(encounter, "completed", 1)


func test_the_next_wave_waits_for_the_last_one() -> void:
	await setup("levies")
	encounter.prepare(director)
	watch_signals(encounter)
	encounter.start()
	await step(200)
	assert_eq(encounter.alive().size(), 3)
	kill(encounter.alive()[0])
	await step(100)
	assert_signal_emit_count(encounter, "wave_started", 1)
	kill(encounter.alive()[0])
	await step(100)
	assert_signal_emit_count(encounter, "wave_started", 2)
	assert_eq(encounter.alive().size(), 5)


func test_never_more_than_eight_active_whoever_brought_them() -> void:
	await setup("levies")
	var crowd := EncounterData.new()
	var wave := EncounterWave.new()
	for i: int in 12:
		var spawn := EncounterSpawn.new()
		spawn.scene = load("res://scenes/enemies/levy.tscn")
		spawn.place = Vector3(0.0, 0.0, -7.0).rotated(Vector3.UP, TAU * i / 12.0)
		wave.spawns.append(spawn)
	crowd.waves.append(wave)
	encounter.data = crowd
	encounter.prepare(director)
	var other: Enemy = (load("res://scenes/enemies/training_dummy.tscn") as PackedScene).instantiate()
	other.position = Vector3(20.0, 0.0, 0.0)
	add_child_autofree(other)
	director.add_actor(other)
	encounter.start()
	await step(60)
	assert_eq(encounter.active_in_arena(), 8)
	assert_eq(encounter.alive().size(), 7)
	kill(encounter.alive()[0])
	await step(3)
	assert_eq(encounter.active_in_arena(), 8, "the next one follows")


func test_nothing_is_created_during_the_fight() -> void:
	await setup("lance_and_shield")
	encounter.prepare(director)
	var bodies: Array[int] = []
	var created: Array[Node] = []
	encounter.enemy_arrived.connect(func(enemy: Enemy) -> void: bodies.append(enemy.get_instance_id()))
	get_tree().node_added.connect(func(node: Node) -> void:
		if node is Enemy and not node.is_node_ready():
			created.append(node))
	encounter.start()
	assert_gt(await _fight(), 0)
	assert_eq(bodies.size(), encounter.data.enemy_count())
	assert_eq(created.size(), 0, "everyone had been in the tree before")


func test_reset_in_the_middle_and_again(moment: int = use_parameters([45, 260, 400])) -> void:
	await setup("lance_and_shield")
	encounter.prepare(director)
	watch_signals(encounter)
	encounter.start()
	await step(moment)
	if moment > 300:
		kill(encounter.alive()[0])
		encounter.alive()[0].begin_sever(opponent)
		await step(5)
	encounter.reset()
	assert_eq(encounter.phase(), Encounter.Phase.READY)
	assert_eq(director.context.actors.size(), 1)
	assert_eq(director.context.tokens.count(), 0)
	assert_eq(get_tree().get_nodes_in_group(TargetPoint.GROUP).size(), 0, "nobody left to lock on to")
	await step(30)
	encounter.start()
	await step(100)
	for enemy: Enemy in encounter.alive():
		assert_eq(enemy.health.current, enemy.config.max_health)
		assert_true((enemy.get_node("TargetPoint") as TargetPoint).is_targetable())
		assert_false(enemy.defense.snapshot().is_immune)
	assert_gt(await _fight(), 0, "can be won the second time")
	assert_signal_emit_count(encounter, "completed", 1)


func test_start_without_prepare_is_reported() -> void:
	await setup("levies")
	encounter.start()
	assert_push_error("was not prepared")
	assert_eq(encounter.phase(), Encounter.Phase.UNPREPARED)


## Twelve bodies, some in the tree and some outside, must all be gone with the level.
func test_leaves_nothing_behind() -> void:
	await setup("lance_and_shield")
	var before: int = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) as int
	encounter.prepare(director)
	encounter.start()
	await step(80)
	encounter.free()
	assert_eq(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) as int, before)
	await step(5)
	assert_eq(director.context.actors.size(), 1)


func test_same_seed_same_fight() -> void:
	var traces: Array[String] = []
	for i: int in 2:
		await setup("lance_and_shield", 5)
		encounter.prepare(director)
		encounter.start()
		var trace := PackedStringArray()
		for tick: int in 500:
			await step()
			for enemy: Enemy in encounter.alive():
				trace.append("%s %.4v" % [enemy.current_state(), enemy.global_position])
		traces.append("\n".join(trace))
		encounter.free()
		opponent.free()
		director.free()
	var a: PackedStringArray = traces[0].split("\n")
	var b: PackedStringArray = traces[1].split("\n")
	for i: int in mini(a.size(), b.size()):
		if a[i] != b[i]:
			gut.p("first difference in line %d of %d: %s | %s" % [i, a.size(), a[i], b[i]])
			break
	assert_true(traces[0] == traces[1])
