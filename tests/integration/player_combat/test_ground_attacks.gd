extends PlayerCombatTestCase


func test_press_is_frame_one_of_the_same_tick(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	await press_and_step(InputActions.LIGHT)
	assert_eq(action_id(), &"l1")
	assert_eq(player.runner.frame(), 1)
	assert_eq(player.current_state(), Player.STATE_ATTACK)


func test_mashed_string_continues_exactly_at_the_cancel_frames(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	var ticks_per_action: Dictionary[StringName, int] = {}
	for tick: int in roundi(160 * hz / 60.0):
		if tick % 4 == 0:
			source.tap(InputActions.LIGHT)
		await step()
		ticks_per_action[action_id()] = ticks_per_action.get(action_id(), 0) + 1
		if action_id() == &"l1" and ticks_per_action.has(&"l4"):
			break
	var per_frame: int = roundi(hz / 60.0)
	assert_eq(ticks_per_action[&"l2"], 20 * per_frame)
	assert_eq(ticks_per_action[&"l3"], 23 * per_frame)
	assert_eq(ticks_per_action[&"l4"], 56 * per_frame, "a finisher follows through")
	assert_eq(ticks_per_action[&"l1"], 21 * per_frame + 1, "then the string starts again without a gap")
	assert_does_not_have(ticks_per_action, &"")


func test_string_is_forgotten_when_the_action_ends() -> void:
	await setup_combat()
	await press_and_step(InputActions.LIGHT)
	await step(38)
	assert_eq(player.current_state(), Player.STATE_GROUNDED, "free after Total")
	await press_and_step(InputActions.LIGHT)
	assert_eq(action_id(), &"l1")


func test_heavy_directions() -> void:
	await setup_combat()
	for expected: Array in [[BACK, &"bh"], [TOWARD, &"th"], [BufferedInput.Direction.NEUTRAL, &"h"]] as Array[Array]:
		await press_and_step(InputActions.HEAVY, expected[0])
		assert_eq(action_id(), expected[1])
		player.teleport(Transform3D.IDENTITY)
	weapon.actions.erase(&"bh")
	await press_and_step(InputActions.HEAVY, BACK)
	assert_eq(action_id(), &"h", "no launcher in the weapon")
	player.teleport(Transform3D.IDENTITY)
	weapon.actions.erase(&"th")
	await press_and_step(InputActions.HEAVY, TOWARD)
	assert_eq(action_id(), &"h", "no gap closer in the weapon")


func test_missing_slots_are_not_legal_and_block_nothing() -> void:
	await setup_combat()
	weapon.actions.clear()
	source.press(InputActions.LIGHT)
	await press_and_step(InputActions.JUMP)
	assert_eq(player.current_state(), Player.STATE_AIRBORNE)
	player.weapon = null
	await press_and_step(InputActions.HEAVY)
	assert_eq(action_id(), &"")


func test_attack_does_not_cancel_into_itself() -> void:
	await setup_combat()
	source.tap(InputActions.HEAVY)
	await step()
	await run_to_frame(45.0)
	source.tap(InputActions.HEAVY)
	await step()
	assert_eq(player.runner.frame(), 46, "past Cancel, still the first one")
	await step(7)
	assert_eq(player.runner.frame(), 53)
	await step()
	assert_eq(player.runner.frame(), 1, "the buffered press starts the second")


func test_heavy_may_follow_a_light_from_its_cancel_frame() -> void:
	await setup_combat()
	await press_and_step(InputActions.LIGHT)
	await run_to_frame(20.0)
	await press_and_step(InputActions.HEAVY)
	assert_eq(action_id(), &"l1")
	await step()
	assert_eq(action_id(), &"h")


func test_dash_waits_for_the_end_of_active(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	await press_and_step(InputActions.LIGHT)
	await run_to_frame(12.0)
	source.press(InputActions.DASH)
	await step_frames(4.0)
	assert_eq(player.runner.frame(), 16, "active frames are never cancelled")
	await step()
	assert_eq(player.current_state(), Player.STATE_DASH)
	assert_eq(action_id(), &"")
	assert_eq(player.dash_frame(), 1)


func test_free_startup_is_dash_and_guard_cancelled_at_once() -> void:
	await setup_combat()
	for expected: Array in [
		[InputActions.DASH, Player.STATE_DASH], [InputActions.GUARD, Player.STATE_GUARD],
	] as Array[Array]:
		await press_and_step(InputActions.LIGHT)
		await step(5)
		await press_and_step(expected[0])
		assert_eq(player.current_state(), expected[1])
		assert_eq(action_id(), &"")
		player.teleport(Transform3D.IDENTITY)


func test_jump_cancel_from_the_cancel_frame() -> void:
	await setup_combat()
	await press_and_step(InputActions.LIGHT)
	await run_to_frame(19.0)
	source.press(InputActions.JUMP)
	await step(2)
	assert_eq(player.runner.frame(), 21)
	await step()
	assert_eq(player.current_state(), Player.STATE_AIRBORNE)


func test_press_during_hitstop_acts_in_the_first_free_tick(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	await press_and_step(InputActions.LIGHT)
	await run_to_frame(20.0)
	player.clock.add_hitstop(14.0)
	source.press(InputActions.LIGHT)
	await step_frames(14.0)
	assert_eq(player.runner.frame(), 20, "frozen")
	await step_frames(1.0)
	assert_eq(player.runner.frame(), 21)
	await step()
	assert_eq(action_id(), &"l2")


func test_two_presses_in_one_tick_both_count() -> void:
	await setup_combat()
	source.press(InputActions.LIGHT)
	await press_and_step(InputActions.DASH)
	assert_eq(player.current_state(), Player.STATE_DASH)
	await step(8)
	assert_eq(player.dash_frame(), 9)
	await step()
	assert_eq(action_id(), &"dl")
	player.teleport(Transform3D.IDENTITY)
	await step()
	source.press(InputActions.LIGHT)
	await press_and_step(InputActions.JUMP)
	assert_eq(player.current_state(), Player.STATE_AIRBORNE)
	await step()
	assert_eq(action_id(), &"al1")


func test_dash_attack_begins_after_the_iframes_and_ends_the_dodge(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	await press_and_step(InputActions.DASH)
	await step_frames(4.0)
	source.press(InputActions.LIGHT)
	while player.current_state() == Player.STATE_DASH and player.dash_frame() < 9:
		await step()
	assert_eq(defense.calls, ["dodge air=false iframes=true"] as Array[String])
	await step_frames(1.0)
	assert_eq(action_id(), &"dl")
	assert_eq(defense.calls[-1], "end_dodge")


func test_heavy_waits_for_the_end_of_a_dash() -> void:
	await setup_combat()
	await press_and_step(InputActions.DASH)
	await step(12)
	await press_and_step(InputActions.HEAVY)
	assert_eq(player.current_state(), Player.STATE_DASH)
	await step(6)
	assert_eq(player.dash_frame(), 20)
	await step()
	assert_eq(action_id(), &"h")


func test_riposte_skips_half_the_startup_once(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	defense.riposte = true
	await press_and_step(InputActions.HEAVY, BACK)
	assert_eq(player.runner.frame(), 8, "7 of 15 are skipped, 8 are left")
	assert_false(defense.riposte, "used up")
	var request := HitRequest.new()
	player.fill_request(request)
	assert_eq(request.stagger_mult, 1.5)
	await run_to_frame(25.0)
	await press_and_step(InputActions.HEAVY)
	assert_eq(action_id(), &"h")
	assert_eq(player.runner.frame(), 1)
	request = HitRequest.new()
	player.fill_request(request)
	assert_eq(request.stagger_mult, 1.0)


func test_armour_is_reported_for_its_frames_only() -> void:
	await setup_combat()
	var light: ActionData = weapon.slot(&"l1")
	light.armour = HitData.Reaction.FLINCH
	light.armour_first_frame = 5
	light.armour_last_frame = 9
	await press_and_step(InputActions.LIGHT)
	var armoured: Array[int] = []
	while player.runner.frame() < 15:
		if defense.armour == HitData.Reaction.FLINCH:
			armoured.append(player.runner.frame())
		await step()
	assert_eq(armoured, [5, 6, 7, 8, 9] as Array[int])


func test_buffer_is_asked_once_per_tick() -> void:
	await setup_combat()
	var counting := CountingConsume.new()
	source.buffer = counting
	source.press(InputActions.LIGHT)
	source.press(InputActions.JUMP)
	await press_and_step(InputActions.GUARD)
	assert_eq(counting.asked.size(), 1)
	assert_has(counting.asked[0], InputActions.LIGHT)
	assert_has(counting.asked[0], InputActions.JUMP)
	assert_eq(player.current_state(), Player.STATE_GUARD, "priority is the buffer's")


class CountingConsume extends InputBuffer:
	var asked: Array[Array] = []

	func consume(legal_actions: Array[StringName]) -> BufferedInput:
		asked.append(legal_actions)
		return super(legal_actions)
