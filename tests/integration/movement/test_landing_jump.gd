extends MovementTestCase
## O-12: a jump press in the last 8 frames before landing is kept for the ground and does not spend the double jump.


## Times one fall from `height`, falls again and presses Jump so that the landing tick is the `ticks_before`-th
## tick, counting the one that reads the press.
func _fall_and_press(height: float, ticks_before: int) -> void:
	await spawn(Vector3(0.0, height, 0.0))
	player.teleport(Transform3D(Basis.IDENTITY, Vector3(0.0, height, 0.0)))
	await step()
	var ticks: int = 0
	while player.current_state() != Player.STATE_GROUNDED:
		await step()
		ticks += 1
	player.teleport(Transform3D(Basis.IDENTITY, Vector3(0.0, height, 0.0)))
	await step()
	clear_signal_watcher()
	watch_signals(player)
	await step(ticks - ticks_before)
	source.tap(InputActions.JUMP)


func test_last_eight_frames_belong_to_the_ground(hz: int = use_parameters(RATES)) -> void:
	await use_rate(hz)
	add_floor()
	for frames: int in [1, 4, 8]:
		await _fall_and_press(4.0, roundi(frames * CombatClock.ticks_per_frame()))
		await step_frames(frames + 2.0)
		assert_signal_emit_count(player, "jumped", 1, "%d frames before landing" % frames)
		assert_signal_emitted_with_parameters(player, "jumped", [false])
		await step_frames(12.0)
		source.tap(InputActions.JUMP)
		await step(2)
		assert_signal_emitted_with_parameters(player, "jumped", [true])
		player.free()


func test_nine_frames_before_landing_is_a_double_jump_at_once(hz: int = use_parameters(RATES)) -> void:
	await use_rate(hz)
	add_floor()
	await _fall_and_press(4.0, roundi(8.0 * CombatClock.ticks_per_frame()) + 1)
	await step(2)
	assert_signal_emitted_with_parameters(player, "jumped", [true])


func test_no_ground_below_means_no_waiting(hz: int = use_parameters(RATES)) -> void:
	await use_rate(hz)
	await spawn(Vector3(0.0, 10.0, 0.0))
	source.tap(InputActions.JUMP)
	await step(2)
	assert_signal_emitted_with_parameters(player, "jumped", [true])


## A wall is no landing, also when Kael presses against it.
func test_a_wall_does_not_hold_the_press_back() -> void:
	await use_rate(60)
	add_box(Vector3(20.0, 40.0, 1.0), Vector3(0.0, 0.0, -1.0))
	await spawn(Vector3(0.0, 10.0, 0.0))
	source.move = Vector2(0.0, 1.0)
	await step(5)
	source.tap(InputActions.JUMP)
	await step(2)
	assert_signal_emitted_with_parameters(player, "jumped", [true])


## The press must never be lost: when the ground that was expected does not come, it becomes the double jump.
func test_vanished_ground_gives_the_press_back(hz: int = use_parameters(RATES)) -> void:
	await use_rate(hz)
	var ground: StaticBody3D = add_box(Vector3(20.0, 1.0, 20.0), Vector3(0.0, -0.5, 0.0))
	await _fall_and_press(4.0, roundi(7.0 * CombatClock.ticks_per_frame()))
	await step(2)
	assert_signal_emit_count(player, "jumped", 0, "kept for the ground")
	ground.collision_layer = 0
	await step_frames(8.0)
	assert_signal_emit_count(player, "jumped", 1)
	assert_signal_emitted_with_parameters(player, "jumped", [true])


## Presses age in real time. When Kael is slowed the ground comes too late for the press, so it acts at once.
func test_slowed_kael_does_not_lose_the_press() -> void:
	await use_rate(60)
	add_floor()
	await _fall_and_press(4.0, 6)
	player.clock.set_slow(&"test", 0.25)
	await step(2)
	assert_signal_emitted_with_parameters(player, "jumped", [true])
