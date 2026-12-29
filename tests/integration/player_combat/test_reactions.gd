extends PlayerCombatTestCase

const R := HitData.Reaction


func _strike(reaction: HitData.Reaction, frames: float, knockback_m: float = 0.0, hitstop: float = 0.0) -> DummyActor:
	var enemy: DummyActor = add_enemy(player.global_position + Vector3(0.0, 0.0, -1.5))
	_strike_from(enemy, reaction, frames, knockback_m, hitstop)
	return enemy


func _strike_from(
	enemy: CombatActor, reaction: HitData.Reaction, frames: float, knockback_m: float = 0.0, hitstop: float = 0.0
) -> void:
	var event: HitEvent = hit_event(enemy, player, HitResult.Outcome.HIT, reaction, frames)
	event.request.hit.knockback_m = knockback_m
	event.request.hit.launch_height_m = 2.0
	event.result.damage = 50.0
	apply(event, hitstop)


func test_control_returns_exactly_after_the_reaction(
	p: Array = use_parameters([[60, 14.0], [120, 14.0], [60, 24.0], [120, 24.0]])
) -> void:
	await setup_combat(p[0])
	_strike(R.FLINCH, p[1], 0.0, 3.0)
	assert_eq(player.current_state(), Player.STATE_REACTION)
	await step_frames(3.0 + p[1] - 5.0)
	source.press(InputActions.LIGHT)
	await step_frames(5.0)
	assert_eq(player.current_state(), Player.STATE_REACTION, "last frame")
	await step()
	assert_eq(action_id(), &"l1", "buffered during the last frames")
	assert_eq(player.runner.frame(), 1)
	assert_signal_emitted_with_parameters(player, "reaction_started", [R.FLINCH, p[1]])
	assert_signal_emit_count(player, "reaction_ended", 1)


func test_knockback_distance_and_curve(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	await start_running()
	var from: Vector3 = player.global_position
	_strike(R.STUMBLE, 24.0, 1.5)
	source.move = Vector2.ZERO
	await step_frames(8.0)
	assert_gt(player.global_position.z - from.z, 0.9, "most of it at the start")
	await step_frames(16.0)
	assert_almost_eq(player.global_position.z - from.z, 1.5, 0.005, "the run adds nothing")
	await step_frames(10.0)
	assert_almost_eq(player.global_position.z - from.z, 1.5, 0.005)


func test_a_hit_interrupts_attack_dash_and_guard() -> void:
	await setup_combat()
	var enemy: DummyActor = add_enemy(Vector3(0.0, 0.0, -1.5))
	for action: StringName in [InputActions.LIGHT, InputActions.DASH, InputActions.GUARD]:
		await press_and_step(action)
		await step(2)
		_strike_from(enemy, R.FLINCH, 14.0)
		assert_eq(player.current_state(), Player.STATE_REACTION, action)
		assert_eq(action_id(), &"")
		await step(20)
	assert_has(defense.calls, "end_dodge")
	assert_has(defense.calls, "end_guard")
	assert_signal_emit_count(player, "dash_ended", 1)


func test_armoured_hit_interrupts_nothing() -> void:
	await setup_combat()
	await press_and_step(InputActions.LIGHT)
	_strike(R.NONE, 0.0)
	assert_eq(action_id(), &"l1")
	assert_eq(player.health.current, 950.0)


func test_tech_roll_from_frame_12_of_a_knockdown(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	_strike(R.KNOCKDOWN, 40.0)
	await step_frames(6.0)
	source.press(InputActions.DASH)
	await step_frames(5.0)
	assert_eq(player.current_state(), Player.STATE_REACTION, "frame 11")
	await step()
	assert_eq(player.current_state(), Player.STATE_DASH)
	assert_signal_emit_count(player, "tech_rolled", 1)


func test_no_dash_out_of_flinch_stumble_and_guard_break() -> void:
	await setup_combat()
	var enemy: DummyActor = add_enemy(Vector3(0.0, 0.0, -1.5))
	for reaction: HitData.Reaction in [R.FLINCH, R.STUMBLE, R.GUARD_BREAK] as Array[HitData.Reaction]:
		_strike_from(enemy, reaction, 20.0)
		await step(13)
		await press_and_step(InputActions.DASH)
		assert_eq(player.current_state(), Player.STATE_REACTION)
		player.teleport(Transform3D.IDENTITY)
		await step(10)


func test_a_weaker_hit_does_not_shorten_a_knockdown() -> void:
	await setup_combat()
	var enemy: DummyActor = _strike(R.KNOCKDOWN, 40.0)
	await step(5)
	_strike_from(enemy, R.FLINCH, 14.0)
	await step(35)
	assert_eq(player.current_reaction(), R.KNOCKDOWN)
	await step()
	assert_eq(player.current_state(), Player.STATE_GROUNDED)


func test_a_later_hit_starts_a_new_reaction() -> void:
	await setup_combat()
	var enemy: DummyActor = _strike(R.FLINCH, 14.0)
	await step(5)
	_strike_from(enemy, R.STUMBLE, 24.0)
	assert_eq(player.current_reaction(), R.STUMBLE)
	await step(24)
	assert_eq(player.current_state(), Player.STATE_REACTION)
	await step()
	assert_eq(player.current_state(), Player.STATE_GROUNDED)
	assert_signal_emit_count(player, "reaction_started", 2)
	assert_signal_emit_count(player, "reaction_ended", 2)


func test_hit_in_the_air_makes_kael_fall() -> void:
	await setup_combat()
	source.press(InputActions.JUMP)
	await step(12)
	var height: float = player.global_position.y
	_strike(R.FLINCH, 14.0)
	await step(5)
	assert_lt(player.global_position.y, height - 0.05)
	await step(9)
	assert_ne(player.current_state(), Player.STATE_GROUNDED)


func test_launched_player_rises() -> void:
	await setup_combat()
	_strike(R.LAUNCH, 40.0)
	var peak: float = 0.0
	for tick: int in 40:
		await step()
		peak = maxf(peak, player.global_position.y)
	assert_almost_eq(peak, 2.0, 0.04)


func test_death_and_revival() -> void:
	await setup_combat()
	source.press(InputActions.LIGHT)
	await step(3)
	var enemy: DummyActor = add_enemy(Vector3(0.0, 0.0, -1.5))
	var event: HitEvent = hit_event(enemy, player, HitResult.Outcome.HIT, R.FLINCH, 14.0)
	event.result.damage = 5000.0
	apply(event, 6.0)
	assert_eq(player.current_state(), Player.STATE_DEAD)
	assert_eq(action_id(), &"")
	assert_signal_emit_count(player, "died", 1)
	source.move = Vector2(1.0, 0.0)
	for action: StringName in [InputActions.LIGHT, InputActions.DASH, InputActions.JUMP, InputActions.GUARD]:
		await press_and_step(action)
	await step(30)
	assert_eq(player.current_state(), Player.STATE_DEAD)
	assert_almost_eq(player.global_position.x, 0.0, 0.001)
	source.move = Vector2.ZERO
	source.press(InputActions.LIGHT)
	await step()
	player.revive(Transform3D(Basis(Vector3.UP, 1.0), Vector3(5.0, 0.0, 5.0)))
	assert_eq(player.health.current, 1000.0)
	assert_eq(player.current_state(), Player.STATE_GROUNDED)
	assert_has(defense.calls, "reset")
	assert_signal_emit_count(player, "revived", 1)
	await step(5)
	assert_eq(action_id(), &"", "old presses are forgotten")
	assert_almost_eq(player.global_position, Vector3(5.0, 0.0, 5.0), Vector3.ONE * 0.01)
	await press_and_step(InputActions.LIGHT)
	assert_eq(action_id(), &"l1")


func test_teleport_does_not_revive() -> void:
	await setup_combat()
	player.health.take(5000.0)
	_strike(R.FLINCH, 14.0)
	player.teleport(Transform3D(Basis.IDENTITY, Vector3(0.0, 3.0, 0.0)))
	await step(60)
	assert_eq(player.current_state(), Player.STATE_DEAD)
	assert_almost_eq(player.global_position.y, 0.0, 0.01, "and he falls to the ground")


## A sweep from the side must not throw Kael sideways out of the fight; it pushes him away and only leans.
func test_a_sweep_pushes_away_from_the_attacker() -> void:
	await setup_combat(60)
	var enemy: DummyActor = add_enemy(Vector3(0.0, 0.0, -2.0))
	var event: HitEvent = hit_event(enemy, player, HitResult.Outcome.HIT, HitData.Reaction.STUMBLE, 20.0)
	event.request.hit.knockback_m = 1.0
	event.direction = Vector3.RIGHT
	apply(event)
	await step(30)
	assert_gt(player.global_position.z, 0.85, "away")
	assert_between(player.global_position.x, 0.1, 0.5, "leaning with the swing")
