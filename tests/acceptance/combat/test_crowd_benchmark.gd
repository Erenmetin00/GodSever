extends GutTest
## The crowd benchmark measures a real fight and says what is missing. Its speed is not judged here.


func test_fight_with_fakes() -> void:
	var parts: CombatKit = CombatKit.fakes()
	var fight: CrowdFight = _crowd()
	fight.allows_room = false
	fight.make_director = parts.director
	fight.make_player = parts.player
	fight.make_enemy = parts.enemy.bind("levy")
	add_child_autofree(fight)
	assert_eq(fight.problems, [] as Array[String])
	await wait_physics_frames(60)
	fight.begin_measuring()
	await wait_physics_frames(600)
	var report: Dictionary = fight.bench_report()
	assert_between(report.director_tick_ms.count as int, 595, 605, "every tick is timed")
	assert_gt(report.director_tick_ms.max as float, 0.0)
	assert_gt(report.contacts as int, 10)
	assert_gt(report.kills as int, 0, "enemies die and come back")
	assert_between(report.active.enemies as int, 5, 8)
	assert_eq(report.active.arena, "plain")
	assert_eq(fight.bench_objections().size(), 1, "missing feedback is reported")


func test_missing_actors_are_reported() -> void:
	var fight: CrowdFight = _crowd()
	fight.allows_room = false
	# A Callable does not keep its object alive.
	var parts: CombatKit = CombatKit.fakes()
	fight.make_player = parts.player
	fight.make_enemy = fight._load_actor.bind("res://scenes/enemies/does_not_exist.tscn")
	add_child_autofree(fight)
	assert_eq(fight.problems, ["no CombatActor in res://scenes/enemies/does_not_exist.tscn"] as Array[String])
	assert_has(fight.bench_objections(), fight.problems[0])


## Only the fight and its arena, because the runner would open a window and end the program.
func _crowd() -> CrowdFight:
	var scene: Node = (load("res://tests/performance/perf_crowd.tscn") as PackedScene).instantiate()
	var fight := scene.get_node("CrowdFight") as CrowdFight
	scene.remove_child(fight)
	scene.free()
	return fight
