extends PlayerCombatTestCase
## GS-PL: a Light pressed 14 to 30 frames after the Cancel frame of L2 (21), so on frame 35 to 51 since its start.


## Plays L1 and L2 and presses Light so that the press falls on `frame` counted from the start of L2.
func _light_on_frame(frame: int) -> void:
	await _reach_second_light()
	await step_frames(frame - 2.0)
	await press_and_step(InputActions.LIGHT)


## Ends with frame 1 of L2 played.
func _reach_second_light() -> void:
	source.tap(InputActions.LIGHT)
	await step()
	await run_to_frame(21.0)
	source.tap(InputActions.LIGHT)
	await step_frames(1.0)
	assert_eq(action_id(), &"l2")
	assert_eq(player.runner.frame(), 1)


func test_what_the_time_of_the_press_selects(p: Array = use_parameters([
	[60, 21, &"l3"], [60, 34, &"l3"], [60, 35, &"pl"], [60, 37, &"pl"], [60, 38, &"pl"], [60, 51, &"pl"], [60, 52, &"l1"],
	[120, 34, &"l3"], [120, 35, &"pl"], [120, 51, &"pl"], [120, 52, &"l1"],
])) -> void:
	await setup_combat(p[0])
	await _light_on_frame(p[1])
	assert_eq(action_id(), p[2])
	assert_eq(player.runner.frame(), 1)


func test_walking_keeps_the_pause() -> void:
	await setup_combat()
	source.move = Vector2(0.0, 1.0)
	await _light_on_frame(48)
	assert_eq(action_id(), &"pl")


func test_time_does_not_pass_in_hitstop() -> void:
	await setup_combat()
	await _reach_second_light()
	await run_to_frame(16.0)
	player.clock.add_hitstop(10.0)
	await step(10 + 34 - 16)
	assert_eq(player.runner.frame(), 34)
	await press_and_step(InputActions.LIGHT)
	assert_eq(action_id(), &"pl")


func test_everything_else_ends_the_memory() -> void:
	await setup_combat()
	for action: StringName in [
		InputActions.DASH, InputActions.JUMP, InputActions.GUARD, InputActions.HEAVY,
	] as Array[StringName]:
		await _reach_second_light()
		await run_to_frame(22.0)
		source.tap(action)
		await step()
		assert_ne(action_id(), &"l2", action)
		# Straight back to standing, still inside the window.
		player.runner.interrupt()
		player.change_state(Player.STATE_GROUNDED)
		await step(16)
		await press_and_step(InputActions.LIGHT)
		assert_ne(action_id(), &"pl", action)
		player.teleport(Transform3D.IDENTITY)
		await step(2)


func test_a_hit_ends_the_memory() -> void:
	await setup_combat()
	var enemy: DummyActor = add_enemy(Vector3(0.0, 0.0, -2.0))
	await _reach_second_light()
	await run_to_frame(22.0)
	apply(hit_event(enemy, player, HitResult.Outcome.HIT, HitData.Reaction.FLINCH, 14.0))
	await step(15)
	await press_and_step(InputActions.LIGHT)
	assert_eq(action_id(), &"l1")


func test_the_string_starts_again_after_the_branch() -> void:
	await setup_combat()
	await _light_on_frame(40)
	await run_to_frame(31.0)
	await press_and_step(InputActions.LIGHT)
	assert_eq(action_id(), &"l1")
