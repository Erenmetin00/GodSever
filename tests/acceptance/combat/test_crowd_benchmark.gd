extends GutTest
## The crowd benchmark measures a real fight and says what is missing. Its speed is not judged here.


func test_fight_with_fakes() -> void:
	var parts: CombatKit = CombatKit.fakes()
	var fight: CrowdFight = _crowd()
	fight.allows_room = false
	fight.make_director = parts.director
	fight.make_player = parts.player
	fight.make_enemy = func(_scene: String) -> CombatActor:
		var enemy: CombatActor = parts.enemy("levy")
		# Eight stand-ins without tokens hardly let the player strike; what counts here is that deaths are noticed.
		(enemy.get_node("HealthComponent") as HealthComponent).maximum = 40.0
		return enemy
	add_child_autofree(fight)
	assert_eq(fight.problems, [] as Array[String])
	await wait_physics_frames(60)
	fight.begin_measuring()
	await wait_physics_frames(1200)
	var report: Dictionary = fight.bench_report()
	assert_between(report.director_tick_ms.count as int, 1195, 1205, "every tick is timed")
	assert_gt(report.director_tick_ms.max as float, 0.0)
	assert_gt(report.contacts as int, 10)
	assert_gt(report.kills as int, 0, "enemies die and come back")
	assert_between(report.active.enemies as int, 5, 8)
	assert_eq(report.active.arena, "plain")
	assert_eq(fight.bench_objections().size(), 2, "missing feedback and missing animated bodies are reported")


func test_missing_actors_are_reported() -> void:
	var fight: CrowdFight = _crowd()
	fight.allows_room = false
	# A Callable does not keep its object alive.
	var parts: CombatKit = CombatKit.fakes()
	fight.make_player = parts.player
	fight.make_enemy = func(_scene: String) -> CombatActor: return fight._load_actor("res://scenes/enemies/does_not_exist.tscn")
	add_child_autofree(fight)
	assert_eq(fight.problems, ["no CombatActor in res://scenes/enemies/does_not_exist.tscn"] as Array[String])
	assert_has(fight.bench_objections(), fight.problems[0])


## The real enemies in the plain arena. Only that the right things are measured, not how fast they are.
func test_all_kinds_take_part() -> void:
	if not ResourceLoader.exists(CrowdFight.SHIELDBEARER):
		pending("needs the enemies of Phase 3")
		return
	var fight: CrowdFight = _crowd()
	fight.allows_room = false
	add_child_autofree(fight)
	fight.begin_measuring()
	await wait_physics_frames(30)
	var report: Dictionary = fight.bench_report()
	assert_eq(fight.problems, [] as Array[String])
	assert_eq(report.active.enemy_kinds, {"levy": 4, "lancer": 2, "shieldbearer": 2} as Dictionary[String, int])


func test_arrivals_of_an_encounter_are_measured() -> void:
	if not ResourceLoader.exists(CrowdFight.ENCOUNTER):
		pending("needs encounters")
		return
	var fight: CrowdFight = _crowd()
	fight.allows_room = false
	fight.fight = "encounter"
	add_child_autofree(fight)
	fight.begin_measuring()
	await wait_physics_frames(300)
	var report: Dictionary = fight.bench_report()
	assert_eq(fight.problems, [] as Array[String])
	assert_gte(report.arrivals as int, 3, "the first wave came")
	assert_eq(report.spawn_ms.count, report.arrivals, "one arrival per tick, each one timed")
	assert_eq((report.scripts_tick_with_spawn_ms.count as int) + (report.scripts_tick_ms.count as int), report.director_tick_ms.count)


## Only the fight and its arena, because the runner would open a window and end the program.
func _crowd() -> CrowdFight:
	var scene: Node = (load("res://tests/performance/perf_crowd.tscn") as PackedScene).instantiate()
	var fight := scene.get_node("CrowdFight") as CrowdFight
	scene.remove_child(fight)
	scene.free()
	return fight
