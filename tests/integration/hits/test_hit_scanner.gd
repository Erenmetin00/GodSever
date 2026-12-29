extends ScanTestCase

## 60 Hz, 120 Hz, a slow of 0.3, and ticks of 5 frames.
const TICKS: Array[float] = [1.0, 0.5, 0.3, 5.0]


## A blade that does not move, so contact depends on the active frames alone.
func _still_action() -> ActionData:
	return sweep_action(12, 4, 0.0)


func test_first_active_frame_is_exact(frames: float = use_parameters(TICKS)) -> void:
	await spawn(Vector3(0, 0, -1.5))
	play(_still_action(), frames)
	assert_eq(events.size(), 1)
	assert_gt(event_elapsed[0], 12.0, "not before frame 13")
	assert_lt(event_elapsed[0], 12.0 + frames + 0.01, "in the tick that plays the start of frame 13")


func test_last_active_frame_is_exact(frames: float = use_parameters([1.0, 0.5, 0.3] as Array[float])) -> void:
	var target: ScanTestActor = await spawn(Vector3(0, 0, -4.5))
	var enter_at: Callable = func(when: float) -> Callable:
		return func(elapsed: float) -> void: target.position.z = -1.5 if elapsed > when else -4.5
	# Arrives in the tick that contains the last piece of frame 16.
	play(_still_action(), frames, enter_at.call(16.0 - frames + 0.01))
	assert_eq(events.size(), 1, "still active until 16")
	events.clear()
	attacker.scanner.begin(null)
	# Arrives in the first tick that begins at or after 16.
	play(_still_action(), frames, enter_at.call(16.0 + frames - 0.01))
	assert_eq(events.size(), 0, "not active after 16")


func test_boundaries_do_not_leak_at_whole_frames() -> void:
	await spawn(Vector3(0, 0, -1.5))
	var action: ActionData = _still_action()
	var scanner: HitScanner = attacker.scanner
	var pose := Transform3D.IDENTITY
	scanner.scan(attacker, action, 11.0, 12.0, pose, pose, events)
	scanner.scan(attacker, action, 16.0, 17.0, pose, pose, events)
	assert_eq(events.size(), 0)
	scanner.scan(attacker, action, 15.0, 16.0, pose, pose, events)
	assert_eq(events.size(), 1)


func test_long_tick_sweeps_only_the_active_part() -> void:
	# The path goes on turning after the hit window.
	var action: ActionData = sweep_action(12, 4)
	action.hits = [hit_data(13, 14)]
	await spawn(Vector3(-1.8, 0, -0.8))
	play(action, 100.0)
	assert_eq(events.size(), 0, "is passed in frame 16")
	action.hits = [hit_data(13, 16)]
	play(action, 100.0)
	assert_eq(events.size(), 1)


func test_thin_target_is_never_tunnelled(frames: float = use_parameters(TICKS)) -> void:
	for degrees: float in [-70.0, -33.0, -4.0, 0.0, 11.0, 47.0, 71.0]:
		var direction := Vector3(sin(deg_to_rad(degrees)), 0.0, -cos(deg_to_rad(degrees)))
		var target: ScanTestActor = await spawn(direction * 2.4, CombatActor.Team.ENEMY, 0.02, 1.85)
		events.clear()
		play(sweep_action(3, 1), frames)
		assert_eq(events.size(), 1, "thin post at %.0f degrees, %.1f frames per tick" % [degrees, frames])
		target.free()


func test_tip_catches_a_thin_target_at_full_reach() -> void:
	await spawn(Vector3(0.0, 0.0, -2.68), CombatActor.Team.ENEMY, 0.02, 1.85)
	play(sweep_action(3, 1), 5.0)
	assert_eq(events.size(), 1)


func test_fast_target_is_taken_where_it_is_now() -> void:
	var target: ScanTestActor = await spawn(Vector3(1.2, 0, -1.5))
	# 1.2 m per tick, far more than any dash; without the update the space still holds the old place.
	play(_still_action(), 1.0, func(elapsed: float) -> void: target.position.x = 1.2 * (14.0 - elapsed))
	assert_eq(events.size(), 1)
	assert_almost_eq(event_elapsed[0], 14.0, 0.001)


func test_attacker_movement_is_interpolated() -> void:
	# Rushes 3 m past a thin target within a single tick.
	await spawn(Vector3(0.0, 0, -1.5), CombatActor.Team.ENEMY, 0.05, 1.85)
	attacker.position.x = -1.5
	await get_tree().physics_frame
	play(sweep_action(1, 1, 0.0), 1.0,
			func(elapsed: float) -> void: attacker.position.x = 1.5 if elapsed > 1.5 else -1.5)
	assert_eq(events.size(), 1)
	assert_almost_eq(events[0].direction, Vector3.RIGHT, Vector3.ONE * 0.01)


func test_attacker_turn_is_interpolated() -> void:
	await spawn(Vector3(0.0, 0, -2.0), CombatActor.Team.ENEMY, 0.05, 1.85)
	attacker.rotation_degrees.y = -80.0
	play(sweep_action(1, 1, 0.0), 1.0,
			func(elapsed: float) -> void: attacker.rotation_degrees.y = 80.0 if elapsed > 1.5 else -80.0)
	assert_eq(events.size(), 1)


func test_one_hit_per_group_until_begin() -> void:
	await spawn(Vector3(0, 0, -1.5))
	var action: ActionData = _still_action()
	attacker.runner.request(action)
	for i: int in 26:
		tick(1.0)
	assert_eq(events.size(), 1)
	play(action, 1.0)
	assert_eq(events.size(), 2, "a new action starts with a clean registry")


func test_each_group_hits_once_and_later_ones_are_marked() -> void:
	await spawn(Vector3(0, 0, -1.5))
	var action: ActionData = _still_action()
	action.hits = [hit_data(13, 14, 0), hit_data(14, 15, 0), hit_data(15, 16, 1)]
	attacker.runner.request(action)
	for i: int in 26:
		tick(1.0)
		if not events.is_empty():
			attacker.runner.mark_connected()
	assert_eq(events.size(), 2)
	assert_false(events[0].request.is_later_hit)
	assert_true(events[1].request.is_later_hit)
	assert_eq(event_elapsed, [13.0, 15.0] as Array[float])


func test_hit_after_a_dodged_one_is_not_a_later_hit() -> void:
	await spawn(Vector3(0, 0, -1.5))
	var action: ActionData = _still_action()
	action.hits = [hit_data(13, 14, 0), hit_data(15, 16, 1)]
	play(action, 1.0)
	assert_eq(events.size(), 2)
	assert_false(events[1].request.is_later_hit)


func test_several_targets_in_the_order_of_contact() -> void:
	var left: ScanTestActor = await spawn(Vector3(-1.4, 0, -1.4))
	var right: ScanTestActor = await spawn(Vector3(1.4, 0, -1.4))
	var middle: ScanTestActor = await spawn(Vector3(0, 0, -2.0))
	for frames: float in TICKS:
		events.clear()
		play(sweep_action(), frames)
		assert_eq(defenders(), [right, middle, left] as Array[CombatActor], "%.1f frames per tick" % frames)


func test_simultaneous_contacts_nearest_first() -> void:
	var far: ScanTestActor = await spawn(Vector3(0, 0, -2.4))
	var near: ScanTestActor = await spawn(Vector3(0, 0, -1.0))
	play(_still_action(), 1.0)
	assert_eq(defenders(), [near, far] as Array[CombatActor])


func test_ignores_self_team_and_dead() -> void:
	await spawn(Vector3(0, 0, -1.0), CombatActor.Team.PLAYER)
	var dead: ScanTestActor = await spawn(Vector3(0, 0, -2.0))
	dead.health.take(5000.0)
	play(_still_action(), 1.0)
	assert_eq(events.size(), 0)


func test_hurtbox_without_owner_finds_its_actor() -> void:
	var target: ScanTestActor = await spawn(Vector3(0, 0, -1.5))
	target.get_node("Hurtbox").owner = null
	play(_still_action(), 1.0)
	assert_eq(defenders(), [target] as Array[CombatActor])


func test_two_hurtboxes_of_one_actor_count_once() -> void:
	var target: ScanTestActor = await spawn(Vector3(0, 0, -1.5))
	target.add_child(ScanTestActor._hurtbox(0.5, 1.85))
	await get_tree().physics_frame
	await get_tree().physics_frame
	play(_still_action(), 1.0)
	assert_eq(events.size(), 1)


func test_event_describes_the_contact() -> void:
	var target: ScanTestActor = await spawn(Vector3(0, 0, -2.0))
	var action: ActionData = sweep_action()
	play(action, 1.0)
	var event: HitEvent = events[0]
	assert_eq(event.attacker, attacker)
	assert_eq(event.defender, target)
	assert_eq(event.action, action)
	assert_eq(event.request.hit, action.hits[0])
	var offset: Vector3 = event.position - target.global_position
	assert_almost_eq(Vector2(offset.x, offset.z).length(), 0.35, 0.03, "on the surface of the target")
	assert_almost_eq(event.position.y, 1.0, 0.15, "at the height of the blade")
	assert_gt(offset.x, 0.1, "on the side the blade comes from")
	assert_almost_eq(event.direction.length(), 1.0, 0.001)
	assert_lt(event.direction.x, -0.9, "right to left")


func test_action_without_path_or_hits_is_harmless() -> void:
	await spawn(Vector3(0, 0, -1.5))
	play(sweep_action(), 1.0)
	events.clear()
	var action: ActionData = sweep_action()
	action.path = null
	play(action, 1.0)
	assert_eq(events.size(), 0)


func test_repeating_the_scan_gives_the_same_events() -> void:
	for x: float in [-1.2, -0.4, 0.4, 1.2]:
		await spawn(Vector3(x, 0, -1.8))
	play(sweep_action(), 0.3)
	var first: Array[HitEvent] = events.duplicate()
	events.clear()
	play(sweep_action(), 0.3)
	assert_eq(events.size(), 4)
	for i: int in first.size():
		assert_eq(events[i].defender, first[i].defender)
		assert_eq(events[i].position, first[i].position)


func test_works_through_the_steps_of_the_director() -> void:
	await spawn(Vector3(0, 0, -1.5))
	attacker.runner.request(_still_action())
	for i: int in 26:
		attacker.tick_clock()
		attacker.runner.advance(attacker.local_frames)
		attacker.collect_hits(events)
	assert_eq(events.size(), 1)
