extends PlayerCombatTestCase
## Execution of Broken enemies (plan, I-29).

var victim: DummyActor


func _broken_at(at: Vector3) -> DummyActor:
	var enemy: DummyActor = add_enemy(at)
	enemy.is_broken_now = true
	return enemy


func _begin(hz: int = 60, distance: float = 2.8) -> void:
	await setup_combat(hz)
	watch_signals(director.context)
	victim = _broken_at(Vector3(0.0, 0.0, -distance))
	await press_and_step(InputActions.SEVER)


func test_runs_75_frames_and_kills_on_45(hz: int = use_parameters(RATES)) -> void:
	await _begin(hz)
	assert_eq(player.current_state(), Player.STATE_SEVER)
	assert_signal_emitted_with_parameters(player, "sever_started", [victim])
	assert_true(player.defence_against(HitEvent.new()).is_immune)
	await step(roundi(45.0 * CombatClock.ticks_per_frame()) - 2)
	assert_eq(victim.sever_calls, ["begin"] as Array[String])
	await step()
	assert_eq(player.sever_frame(), 45)
	assert_eq(victim.sever_calls, ["begin", "end true"] as Array[String])
	assert_signal_emitted_with_parameters(director.context, "severed", [player, victim])
	assert_true(player.clock.is_in_hitstop())
	assert_true(victim.clock.is_in_hitstop())
	await step_frames(14.0 + 30.0)
	assert_eq(player.current_state(), Player.STATE_SEVER)
	await step()
	assert_eq(player.current_state(), Player.STATE_GROUNDED)
	assert_signal_emitted_with_parameters(player, "sever_ended", [true])
	assert_signal_emit_count(director.context, "severed", 1)
	assert_false(player.defence_against(HitEvent.new()).is_immune)


func test_closes_in_and_turns(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	victim = _broken_at(Vector3(-2.0, 0.0, -1.8))
	await press_and_step(InputActions.SEVER)
	await step_frames(10.0)
	var way: Vector3 = Motor.horizontal_of(victim.global_position - player.global_position)
	assert_almost_eq(way.length(), player.combat_config.sever_distance_m, 0.01)
	assert_almost_eq((-player.global_basis.z).angle_to(way), 0.0, 0.01)


func test_skip_after_30_frames_kills_at_once() -> void:
	await _begin()
	await step(28)
	source.tap(InputActions.DASH)
	await step()
	assert_eq(player.sever_frame(), 30, "too early, waits in the buffer")
	assert_eq(victim.sever_calls, ["begin"] as Array[String])
	await step()
	assert_eq(player.current_state(), Player.STATE_DASH)
	assert_eq(victim.sever_calls, ["begin", "end true"] as Array[String])
	assert_signal_emitted_with_parameters(player, "sever_ended", [true])
	assert_signal_emit_count(director.context, "severed", 1)
	assert_false(player.clock.is_in_hitstop(), "a skip must feel immediate")


func test_without_a_victim_the_press_waits() -> void:
	await setup_combat()
	victim = add_enemy(Vector3(0.0, 0.0, -2.0))
	source.press(InputActions.SEVER)
	await step(5)
	assert_eq(player.current_state(), Player.STATE_GROUNDED)
	source.tap(InputActions.DASH)
	await step()
	assert_eq(player.current_state(), Player.STATE_DASH, "blocks nothing")
	player.teleport(Transform3D.IDENTITY)
	victim.is_broken_now = true
	await step()
	assert_eq(player.current_state(), Player.STATE_SEVER, "7 frames after the press")


func test_reach() -> void:
	await setup_combat()
	for place: Array in [
		[Vector3(0.0, 0.0, -3.1), false], [Vector3(0.0, 0.0, -2.9), true], [Vector3(0.0, 0.0, 2.0), false],
		[Vector3(1.8, 0.0, -0.9), false], [Vector3(1.6, 0.0, -1.1), true], [Vector3(0.0, 2.0, -1.5), false],
	] as Array[Array]:
		var enemy: DummyActor = _broken_at(place[0])
		assert_eq(SeverState.find_victim(player, Vector3.ZERO) == enemy, place[1], str(place[0]))
		enemy.free()


func test_the_locked_victim_comes_first() -> void:
	await setup_combat()
	var near: DummyActor = _broken_at(Vector3(0.0, 0.0, -1.0))
	var locked: DummyActor = _broken_at(Vector3(1.8, 0.0, -2.0))
	assert_eq(SeverState.find_victim(player, Vector3.ZERO), near)
	assert_eq(SeverState.find_victim(player, Vector3(1.8, 0.0, -2.0).normalized()), locked)
	locked.is_broken_now = false
	assert_eq(SeverState.find_victim(player, Vector3(1.8, 0.0, -2.0).normalized()), near)


func test_ranks_above_a_dash_and_needs_a_free_moment() -> void:
	await setup_combat()
	victim = _broken_at(Vector3(0.0, 0.0, -2.0))
	source.tap(InputActions.HEAVY)
	await step()
	await run_to_frame(30.0)
	source.tap(InputActions.DASH)
	source.tap(InputActions.SEVER)
	await step()
	assert_eq(action_id(), &"h", "Cancel is frame 32")
	await step()
	assert_eq(player.current_state(), Player.STATE_SEVER)


func test_not_in_the_air() -> void:
	await setup_combat()
	victim = _broken_at(Vector3(0.0, 0.0, -2.0))
	source.tap(InputActions.JUMP)
	await step(3)
	await press_and_step(InputActions.SEVER)
	assert_eq(player.current_state(), Player.STATE_AIRBORNE)


func test_a_vanished_victim_frees_kael(how: String = use_parameters(["free", "queue_free", "leave"])) -> void:
	await _begin()
	await step(10)
	match how:
		"free":
			victim.free()
		"queue_free":
			victim.queue_free()
		"leave":
			director.remove_actor(victim)
	await step(2)
	assert_eq(player.current_state(), Player.STATE_GROUNDED)
	assert_signal_emitted_with_parameters(player, "sever_ended", [false])
	assert_signal_not_emitted(director.context, "severed")
	assert_false(player.defence_against(HitEvent.new()).is_immune)


func test_a_refused_or_released_victim_frees_kael(refuses: bool = use_parameters([true, false])) -> void:
	await setup_combat()
	watch_signals(director.context)
	victim = _broken_at(Vector3(0.0, 0.0, -2.0))
	victim.refuses_sever = refuses
	await press_and_step(InputActions.SEVER)
	if not refuses:
		await step(35)
		victim.break_free()
	await step()
	assert_eq(player.current_state(), Player.STATE_GROUNDED)
	assert_eq(victim.sever_calls, ["begin"] as Array[String])
	assert_signal_emitted_with_parameters(player, "sever_ended", [false])
	assert_signal_not_emitted(director.context, "severed")
	assert_false(player.defence_against(HitEvent.new()).is_immune)


func test_a_victim_freed_after_its_death_changes_nothing() -> void:
	await _begin()
	await step(50)
	victim.free()
	await step(20)
	assert_eq(player.current_state(), Player.STATE_SEVER)
	await step(30)
	assert_signal_emitted_with_parameters(player, "sever_ended", [true])


func test_freed_kael_releases_the_victim(is_queued: bool = use_parameters([false, true])) -> void:
	await _begin()
	await step(35)
	if is_queued:
		player.queue_free()
	else:
		player.free()
	await step(2)
	assert_eq(victim.sever_calls, ["begin", "end false"] as Array[String])


func test_teleport_releases_the_victim() -> void:
	await _begin()
	await step(35)
	player.teleport(Transform3D.IDENTITY)
	assert_eq(victim.sever_calls, ["begin", "end false"] as Array[String])
	assert_signal_not_emitted(director.context, "severed")
	assert_false(player.defence_against(HitEvent.new()).is_immune)
