extends "res://tests/acceptance/support/combat/combat_cases.gd"
## Proves the end-to-end tests: a small correct fighter passes all of them, planted mistakes are found.


class SequentialDirector extends ReferenceDirector:
	## Applies each hit before the next one counts, so whoever comes first wins.
	func _apply(event: HitEvent) -> void:
		if not event.attacker.is_dead():
			super(event)


func kit() -> CombatKit:
	return CombatKit.fakes()


func after_each() -> void:
	ReferenceDefense.window_error = 0
	ReferenceFighter.eats_presses_in_hitstop = false
	ReferenceFighter.stun_error = 0.0
	ReferenceFighter.string_error = 0.0
	ReferenceFighter.riposte_skip_error = 0
	await super()


func spoiled(change: Callable) -> CombatKit:
	var parts: CombatKit = kit()
	parts.spoil_scanner = change
	return parts


func test_mistakes_of_the_player_are_caught() -> void:
	ReferenceFighter.string_error = 1.0
	assert_gt((await offence().light_string()).size(), 0, "string continues one frame late")
	ReferenceFighter.string_error = 0.0
	ReferenceFighter.riposte_skip_error = 1
	assert_gt((await offence().riposte(&"l1")).size(), 0, "Riposte one frame too fast")
	ReferenceFighter.stun_error = -1.0
	assert_gt((await defence().stun(REACTIONS.FLINCH, 14.0)).size(), 0, "stun one frame short")
	ReferenceFighter.eats_presses_in_hitstop = true
	assert_gt((await offence().presses_in_hitstop(1, 30)).size(), 0, "hitstop eats presses")


func test_shifted_windows_are_caught() -> void:
	ReferenceDefense.window_error = 1
	assert_gt((await defence().dash_windows(false)).size(), 0, "ground dash")
	assert_gt((await defence().dash_windows(true)).size(), 0, "air dash")
	assert_gt((await defence().guard_windows(CLASSES.NORMAL)).size(), 0, "guard")
	assert_gt((await defence().real_enemy("levy")).size(), 0, "guard against an enemy scene")


func test_late_scanner_is_caught() -> void:
	var late: Callable = func(scanner: HitScanner) -> void: (scanner as ReferenceScanner).frame_error = 1
	assert_gt((await OffenceMeasures.new(self, spoiled(late)).single_attack(&"h")).size(), 0)


func test_tunnelling_is_caught() -> void:
	var blind: Callable = func(scanner: HitScanner) -> void: (scanner as ReferenceScanner).checks_only_the_end = true
	assert_gt((await ClashMeasures.new(self, spoiled(blind)).arc(5.0)).size(), 0)


func test_unfair_trade_is_caught() -> void:
	var parts: CombatKit = kit()
	parts.spoiled_director = SequentialDirector.new
	assert_gt((await ClashMeasures.new(self, parts).trade(500.0, false)).size(), 0)


func test_missing_scene_is_a_failure() -> void:
	var parts: CombatKit = CombatKit.game()
	assert_null(parts.enemy("does_not_exist"))
	assert_string_contains(parts.problems[0], "res://scenes/enemies/does_not_exist.tscn")


## The fakes calculate distances, but the real scanner asks the physics server. It must see hurtboxes where they are
## after every tick, although the bench runs many ticks within one physics frame.
func test_bench_keeps_the_physics_server_up_to_date() -> void:
	var measures: DefenceMeasures = defence()
	var bench: CombatBench = await measures.duel()
	var probe := bench.get_node("probe") as Node3D
	for x: float in [5.0, -5.0, 12.0]:
		var before: Vector3 = probe.global_position
		probe.global_position = Vector3(x, 0.0, 0.0)
		bench.step()
		assert_eq(_hurtboxes_at(bench, probe.global_position), 1, "at the new place")
		assert_eq(_hurtboxes_at(bench, before), 0, "no longer at the old one")
	measures.finish()


func _hurtboxes_at(bench: CombatBench, feet: Vector3) -> int:
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.2
	query.shape = ball
	query.transform.origin = feet + Vector3.UP
	query.collision_mask = CombatActor.HURTBOX_LAYER
	query.collide_with_areas = true
	query.collide_with_bodies = false
	return bench.find_world_3d().direct_space_state.intersect_shape(query).size()
