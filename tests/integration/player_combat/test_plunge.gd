extends PlayerCombatTestCase
## GS-AH (plan, I-22).

const HIGH := 12.0


func _fall_from(height: float, hz: int = 60) -> void:
	await setup_combat(hz)
	player.teleport(Transform3D(Basis.IDENTITY, Vector3(0.0, height, 0.0)))
	await step()
	await press_and_step(InputActions.HEAVY)


func test_startup_holds_the_height_then_he_falls_at_a_fixed_speed(hz: int = use_parameters(RATES)) -> void:
	await _fall_from(HIGH, hz)
	assert_eq(action_id(), &"ah")
	var height: float = player.global_position.y
	await run_to_frame(14.0)
	assert_almost_eq(player.global_position.y, height, 0.0001)
	await step_frames(10.0)
	assert_design(height - player.global_position.y, 28.0 / 6.0, "way of 10 plunge frames m")
	assert_eq(player.runner.phase(), ActionRunner.Phase.ACTIVE)


func test_active_lasts_until_landing_then_the_last_group_and_recovery(
	p: Array = use_parameters([[60, 1.0], [60, HIGH], [120, 1.0], [120, HIGH]])
) -> void:
	await _fall_from(p[1], p[0])
	while not player.motor.grounded:
		assert_lt(player.runner.frame(), 19, "no landing strike in the air")
		await step()
	assert_signal_emit_count(player, "plunge_landed", 1)
	assert_signal_emit_count(player, "landed", 1)
	await step_frames(1.0)
	assert_eq(player.runner.frame(), 19)
	await step_frames(3.0)
	assert_eq(player.runner.phase(), ActionRunner.Phase.ACTIVE)
	await step_frames(30.0)
	assert_true(player.runner.is_complete())
	await step()
	assert_eq(player.current_state(), Player.STATE_GROUNDED)
	assert_signal_emit_count(player, "plunge_landed", 1)


func test_whoever_is_met_on_the_way_down_is_hit_once_and_again_on_landing(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	var plunge: ActionData = weapon.slot(&"ah")
	plunge.path = HitPathData.new()
	plunge.path.frames = [0.0, 52.0]
	plunge.path.grips = [Vector3(0.0, 1.0, 0.0), Vector3(0.0, 1.0, 0.0)]
	plunge.path.directions = [Vector3.DOWN, Vector3.DOWN]
	plunge.path.length_m = 1.0
	plunge.path.radius_m = 0.8
	var enemy: DummyActor = add_enemy(Vector3(0.0, 0.0, -0.8))
	_give_hurtbox(enemy)
	var frames: Array[int] = []
	player.hit_dealt.connect(func(_event: HitEvent) -> void: frames.append(player.runner.frame()))
	player.teleport(Transform3D(Basis.IDENTITY, Vector3(0.0, 9.0, 0.0)))
	await step()
	await press_and_step(InputActions.HEAVY)
	await step_frames(90.0)
	assert_eq(frames, [18, 19] as Array[int], "once in the held fall, once on landing")


func test_out_of_the_world_the_action_ends() -> void:
	await setup_combat(60, Vector3(0.0, 60.0, 0.0), false)
	await press_and_step(InputActions.HEAVY)
	await step(14 + 119)
	assert_eq(action_id(), &"ah")
	await step(2)
	assert_eq(action_id(), &"")
	assert_eq(player.current_state(), Player.STATE_AIRBORNE)
	await press_and_step(InputActions.DASH)
	assert_eq(player.current_state(), Player.STATE_DASH, "Kael is free again")


func test_nothing_cancels_the_fall() -> void:
	await _fall_from(HIGH)
	for action: StringName in [InputActions.DASH, InputActions.JUMP, InputActions.LIGHT] as Array[StringName]:
		source.tap(action)
		await step(9)
		assert_eq(action_id(), &"ah")


func test_follows_an_aerial_light_from_its_cancel_frame() -> void:
	await setup_combat(60, Vector3(0.0, 60.0, 0.0), false)
	source.tap(InputActions.LIGHT)
	await step()
	await run_to_frame(16.0)
	await press_and_step(InputActions.HEAVY)
	assert_eq(action_id(), &"al1")
	await step()
	assert_eq(action_id(), &"ah")


func test_a_hit_ends_it_in_the_air() -> void:
	await _fall_from(HIGH)
	await step(20)
	var enemy: DummyActor = add_enemy(Vector3(0.0, 0.0, -2.0))
	apply(hit_event(enemy, player, HitResult.Outcome.HIT, HitData.Reaction.STUMBLE, 24.0))
	await step()
	assert_eq(player.current_state(), Player.STATE_REACTION)
	assert_eq(action_id(), &"")


func _give_hurtbox(enemy: DummyActor) -> void:
	var area := Area3D.new()
	area.collision_layer = CombatActor.HURTBOX_LAYER
	area.collision_mask = 0
	area.monitoring = false
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.75
	shape.shape = capsule
	shape.position.y = 0.925
	area.add_child(shape)
	enemy.add_child(area)
