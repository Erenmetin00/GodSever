extends PlayerCombatTestCase
## Random presses and random hits. No state may get stuck or leave components behind.

const SECONDS := 12
const PRESSES: Array[StringName] = [
	InputActions.LIGHT, InputActions.LIGHT, InputActions.HEAVY, InputActions.DASH, InputActions.JUMP, InputActions.GUARD,
]

var random := RandomNumberGenerator.new()


func _random_input() -> void:
	source.move = Vector2.from_angle(random.randf_range(-PI, PI)) * float(random.randi_range(0, 2) > 0)
	source.dash_held = random.randf() < 0.3
	var action: StringName = PRESSES[random.randi() % PRESSES.size()]
	source.press(action, random.randi_range(0, 2) as BufferedInput.Direction)
	if random.randf() < 0.6:
		source.release(action)


func _random_hit(enemy: DummyActor) -> void:
	var outcome: HitResult.Outcome = random.randi_range(1, 6) as HitResult.Outcome
	var reaction := HitData.Reaction.NONE
	if outcome == HitResult.Outcome.HIT:
		reaction = random.randi_range(0, 4) as HitData.Reaction
	elif outcome == HitResult.Outcome.GUARD_BROKEN:
		reaction = HitData.Reaction.GUARD_BREAK
	var event: HitEvent = hit_event(enemy, player, outcome, reaction, random.randf_range(5.0, 40.0))
	event.request.hit.knockback_m = random.randf_range(0.0, 2.0)
	apply(event, random.randi_range(0, 8))


func _check_invariants() -> bool:
	var state: StringName = player.current_state()
	var is_attacking: bool = state == Player.STATE_ATTACK
	return (is_attacking == player.runner.is_running() and player.global_position.is_finite()
			and player.global_position.y > -0.05)


func _run(hz: int, random_seed: int) -> PackedVector3Array:
	random.seed = random_seed
	await setup_combat(hz, Vector3.ZERO, false)
	for slot: StringName in weapon.actions:
		weapon.actions[slot].motion_keys = [Vector2(0, 0), Vector2(12, 1.0)]
	var enemy: DummyActor = add_enemy(Vector3(0.0, 0.0, -2.0))
	var path := PackedVector3Array()
	var seen: Dictionary[StringName, bool] = {}
	var broken: int = 0
	for tick: int in SECONDS * hz:
		if tick % roundi(hz * 0.15) == 0:
			_random_input()
		if tick % roundi(hz * 0.8) == 0:
			_random_hit(enemy)
		await step()
		path.append(player.global_position)
		seen[player.current_state()] = true
		broken += int(not _check_invariants())
	assert_eq(broken, 0, "ticks with broken invariants")
	assert_eq(seen.size(), 6, "every state but death: %s" % [seen.keys()])
	source.move = Vector2.ZERO
	for action: StringName in PRESSES:
		source.release(action)
	await step_frames(120.0)
	assert_eq(player.current_state(), Player.STATE_GROUNDED, "nothing stuck")
	assert_eq(defense.calls.count("guard"), defense.calls.count("end_guard"))
	assert_eq(defense.calls.count("end_dodge"), defense.calls.filter(
			func(call: String) -> bool: return call.begins_with("dodge")).size())
	director.remove_actor(player)
	director.remove_actor(enemy)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	return path


func test_random_fights_repeat_exactly(p: Array = use_parameters([[60, 1], [60, 2], [120, 3]])) -> void:
	add_floor()
	var first: PackedVector3Array = await _run(p[0], p[1])
	assert_eq(await _run(p[0], p[1]), first)
