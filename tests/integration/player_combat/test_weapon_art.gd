extends PlayerCombatTestCase
## GS-WA (plan, I-24) and the cancel rules of arts.


func test_starts_at_once_on_the_ground_only(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	await press_and_step(InputActions.WEAPON_ART)
	assert_eq(action_id(), &"wa")
	assert_eq(player.runner.frame(), 1)
	player.teleport(Transform3D.IDENTITY)
	source.tap(InputActions.JUMP)
	await step(12)
	await press_and_step(InputActions.WEAPON_ART)
	assert_eq(action_id(), &"")


func test_the_stance_is_raised_for_its_frames_only(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	await press_and_step(InputActions.WEAPON_ART)
	var frames: Dictionary[int, bool] = {}
	while player.runner.is_running():
		if defense.absorb < 1.0:
			frames[player.runner.frame()] = true
		await step()
	assert_eq(frames.keys(), range(1, 21))
	assert_eq(defense.calls.count("absorb 0.5"), 1, "raised once, so a used stance stays used")


func test_the_stance_ends_with_the_action() -> void:
	await setup_combat()
	await press_and_step(InputActions.WEAPON_ART)
	await step(5)
	player.teleport(Transform3D.IDENTITY)
	assert_eq(defense.absorb, 1.0)


## With the real component and resolver.
func test_one_hit_is_absorbed_and_the_next_one_hurts() -> void:
	await setup_combat()
	var real := DefenseComponent.new()
	real.config = defense.config
	add_child_autofree(real)
	player.defense = real
	var enemy: DummyActor = add_enemy(Vector3(0.0, 0.0, -2.0))
	await press_and_step(InputActions.WEAPON_ART)
	await step(4)
	for expected: Array in [[50.0, &"wa"], [100.0, &""]] as Array[Array]:
		var event: HitEvent = hit_event(enemy, player, HitResult.Outcome.HIT)
		event.request.hit.power = 100.0
		event.request.hit.attack_class = HitData.AttackClass.UNPARRYABLE
		event.result = HitResolver.resolve(event.request, player.defence_against(event), real.config)
		assert_eq(event.result.damage, expected[0])
		apply(event)
		await step(3)
		assert_eq(action_id(), expected[1])


func test_follows_attacks_from_cancel_and_a_committed_finisher_8_after_active() -> void:
	await setup_combat()
	source.tap(InputActions.LIGHT)
	await step()
	await run_to_frame(20.0)
	await press_and_step(InputActions.WEAPON_ART)
	assert_eq(action_id(), &"l1")
	await step()
	assert_eq(action_id(), &"wa", "Cancel frame 22")
	player.teleport(Transform3D.IDENTITY)
	source.press(InputActions.HEAVY)
	await step(25)
	source.release(InputActions.HEAVY)
	await step()
	await run_to_frame(50.0)
	await press_and_step(InputActions.WEAPON_ART)
	assert_eq(action_id(), &"hc", "frame 51 is the eighth after Active")
	await step()
	assert_eq(action_id(), &"wa")


func test_does_not_cancel_into_itself() -> void:
	await setup_combat()
	await press_and_step(InputActions.WEAPON_ART)
	await run_to_frame(45.0)
	await press_and_step(InputActions.WEAPON_ART)
	assert_eq(player.runner.frame(), 46)


func test_gap_closer_and_branch_do_not_cancel_into_themselves() -> void:
	await setup_combat()
	source.tap(InputActions.HEAVY, TOWARD)
	await step()
	assert_eq(action_id(), &"th")
	await run_to_frame(43.0)
	source.tap(InputActions.HEAVY, TOWARD)
	await step(2)
	assert_eq(player.runner.frame(), 45, "past Cancel 32")
	source.tap(InputActions.HEAVY)
	await step()
	assert_eq(action_id(), &"h", "another heavy may follow")


func test_waits_for_the_end_of_a_dash() -> void:
	await setup_combat()
	source.tap(InputActions.DASH)
	await step(13)
	await press_and_step(InputActions.WEAPON_ART)
	await step(6)
	assert_eq(player.dash_frame(), 20)
	await step()
	assert_eq(action_id(), &"wa")
