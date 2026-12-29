extends KaelTestCase
## The animated body against the real player: what is shown, when it freezes, where the hands are.


## One rendered frame at the end of the last tick.
func render() -> void:
	kael._process(DELTA)
	weapon._process(DELTA)
	kael.skeleton().advance(DELTA)
	# Otherwise the modifiers run at the end of the engine's frame.
	kael.skeleton().notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)


func setup_manual(hz: int = 60) -> void:
	await setup_kael(hz)
	kael.set_process(false)
	weapon.set_process(false)
	kael.skeleton().modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL


## The attack state moves the runner, so it has to be there; which attack runs in it does not matter.
func start(slot: StringName, skip: int = 0) -> ActionData:
	var action: ActionData = WEAPON.slot(slot)
	if player.current_state() != Player.STATE_ATTACK:
		source.press(InputActions.LIGHT)
		await step(2)
	player.runner.interrupt()
	assert_true(player.runner.request(action, skip))
	return action


func ahead(metres: float) -> Vector3:
	return player.global_transform * Vector3(0.0, 0.0, -metres)


## In Kael's own space: turning the actor is the player's business.
func chest() -> Quaternion:
	return (player.global_transform.affine_inverse() * bone(&"UpperChest")).basis.get_rotation_quaternion()


func test_attack_shows_the_frame_of_the_runner(hz: int = use_parameters(RATES)) -> void:
	await setup_manual(hz)
	source.press(InputActions.LIGHT)
	await step(2)
	var seen: int = 0
	for i: int in 30 * hz / 60:
		render()
		if player.runner.is_running():
			seen += 1
			assert_eq(kael.shown_clip(), player.runner.action.animation)
			assert_between(kael.shown_frame(), player.runner.previous_elapsed - 0.001, player.runner.elapsed + 0.001)
		await step()
	assert_gt(seen, 20)


func test_riposte_starts_late_instead_of_fast() -> void:
	await setup_manual()
	await start(&"h", 10)
	await step(2)
	render()
	assert_eq(kael.shown_clip(), &"kael_gs_h")
	assert_gte(kael.shown_frame(), 10.0)
	assert_lt(kael.shown_frame(), 13.0)


func test_hitstop_freezes_body_and_weapon() -> void:
	await setup_manual()
	await start(&"l1")
	await step(14)
	player.clock.add_hitstop(10.0)
	# step() returns before the tick it waited for is processed.
	await step(2)
	assert_eq(player.local_frames, 0.0)
	render()
	var hand: Transform3D = bone(&"RightHand")
	var foot: Transform3D = bone(&"LeftFoot")
	for i: int in 5:
		await step()
		render()
		assert_almost_eq(bone(&"LeftFoot").origin, foot.origin, Vector3.ONE * 0.0005)
		assert_almost_eq(bone(&"RightHand").origin, hand.origin, Vector3.ONE * 0.0005)


func test_hands_hold_the_handle_through_a_string() -> void:
	await setup_manual()
	var worst: float = 0.0
	for slot: StringName in [&"l1", &"l2", &"l3", &"l4", &"h", &"bh", &"sw"]:
		var action: ActionData = await start(slot)
		for i: int in action.cancel_frame:
			await step()
			render()
			worst = maxf(worst, kael.hands().right_gap_m)
	gut.p("largest gap at the right hand: %.1f cm" % (worst * 100.0))
	assert_lt(worst, 0.06)


func test_no_bone_jumps_when_clips_change() -> void:
	await setup_manual()
	render()
	var last: Quaternion = chest()
	var worst: float = 0.0
	var what: String = ""
	source.press(InputActions.LIGHT)
	for i: int in 150:
		if i == 25:
			source.press(InputActions.DASH)
		elif i == 60:
			source.press(InputActions.GUARD)
		elif i == 75:
			source.release(InputActions.GUARD)
		elif i == 90:
			source.press(InputActions.HEAVY)
		await step()
		render()
		var now: Quaternion = chest()
		if now.angle_to(last) > worst:
			worst = now.angle_to(last)
			what = "%s %.1f" % [kael.shown_clip(), kael.shown_frame()]
		last = now
	gut.p("largest turn of the chest in a frame: %.0f degrees at %s" % [rad_to_deg(worst), what])
	assert_lt(rad_to_deg(worst), 45.0)


func test_runs_jumps_and_lands() -> void:
	await setup_manual()
	source.move = Vector2(0.0, -1.0)
	await step(30)
	assert_eq(kael.locomotion(), KaelLocomotion.MOVE)
	source.move = Vector2.ZERO
	await step(20)
	source.press(InputActions.JUMP)
	await step(4)
	assert_eq(kael.locomotion(), KaelLocomotion.RISE)
	var seen: Array[StringName] = []
	for i: int in 90:
		await step()
		if seen.is_empty() or seen[-1] != kael.locomotion():
			seen.append(kael.locomotion())
	assert_has(seen, KaelLocomotion.FALL)
	assert_eq(seen[-1], KaelLocomotion.LAND, "stays there; the tree goes on to standing by itself")


func test_guard_dash_and_reactions_show_their_clips() -> void:
	await setup_manual()
	source.press(InputActions.GUARD)
	await step(3)
	assert_eq(kael.shown_clip(), KaelClips.GUARD)
	source.release(InputActions.GUARD)
	await step(30)
	assert_eq(kael.shown_clip(), &"")
	source.press(InputActions.DASH)
	await step(3)
	assert_eq(kael.shown_clip(), KaelClips.DASH)
	await step(60)
	hit(ahead(2.0), HitResult.Outcome.HIT, HitData.Reaction.STUMBLE, 24.0)
	await step(2)
	assert_eq(kael.shown_clip(), KaelClips.STUMBLE_FRONT)
	await step(60)
	assert_eq(kael.shown_clip(), &"")
	hit(ahead(-2.0), HitResult.Outcome.HIT, HitData.Reaction.KNOCKDOWN, 40.0)
	await step(5)
	assert_eq(kael.shown_clip(), KaelClips.KNOCKDOWN)
	var seen: Array[StringName] = []
	for i: int in 60:
		await step()
		if kael.shown_clip() not in seen:
			seen.append(kael.shown_clip())
	assert_eq(seen, [KaelClips.KNOCKDOWN, KaelClips.GET_UP, &""] as Array[StringName])


func test_a_flinch_is_added_and_fades() -> void:
	await setup_manual()
	await step(30)
	render()
	var still: Quaternion = bone(&"Head").basis.get_rotation_quaternion()
	hit(Vector3(0, 0, -2), HitResult.Outcome.HIT, HitData.Reaction.FLINCH, 14.0)
	var largest: float = 0.0
	for i: int in 40:
		await step()
		render()
		largest = maxf(largest, bone(&"Head").basis.get_rotation_quaternion().angle_to(still))
	assert_gt(rad_to_deg(largest), 10.0)
	assert_lt(rad_to_deg(bone(&"Head").basis.get_rotation_quaternion().angle_to(still)), 5.0)


func test_every_kael_has_his_own_tree() -> void:
	await setup_kael()
	assert_ne(kael.tree.tree_root, (load("res://scenes/characters/kael_animation_tree.tres")))


func test_combat_runs_without_the_visual() -> void:
	await use_rate(60)
	add_floor()
	director = CombatDirector.new()
	add_child_autofree(director)
	player = PLAYER_SCENE.instantiate()
	player.weapon = WEAPON
	source = ScriptedIntentSource.new()
	player.add_child(source)
	var visual: Node = player.get_node("Visual")
	player.remove_child(visual)
	visual.free()
	add_child_autofree(player)
	director.add_actor(player)
	await step(5)
	source.press(InputActions.LIGHT)
	await step(3)
	assert_eq(player.runner.action.id, &"gs_l1")


func test_a_kael_that_never_enters_the_tree_leaves_nothing_behind() -> void:
	var before: int = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	KAEL.instantiate().free()
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), before)


func test_the_fist_stays_around_the_handle_in_a_jump() -> void:
	# With the engine's own frames: made by hand, the interpolated transforms are never a tick old.
	await setup_kael()
	var off := PackedFloat32Array()
	kael.skeleton().skeleton_updated.connect(func() -> void:
		# Middle of the fist: in front of the wrist (tools/blender/kael/rig.py).
		var fist: Vector3 = weapon.global_transform.affine_inverse() * (bone(&"RightHand") * Vector3(0.0, 0.08, 0.0))
		off.append(Vector2(fist.x, fist.y).length()))
	source.press(InputActions.JUMP)
	await step(50)
	var seen: Array = Array(off)
	assert_gt(seen.size(), 5)
	assert_lt(seen.max() as float, 0.05)


func test_the_charge_holds_the_pose_from_which_its_release_goes_on(hz: int = use_parameters(RATES)) -> void:
	await setup_manual(hz)
	source.press(InputActions.HEAVY)
	await step_frames(40.0)
	render()
	assert_eq(player.current_state(), Player.STATE_CHARGE)
	assert_eq(kael.shown_clip(), KaelClips.CHARGE)
	var release: ActionData = WEAPON.slot(&"hc")
	var held: Vector3 = release.path.grip_at(release.charge_skip_frames)
	assert_lt(weapon.shown_grip().distance_to(held), 0.03, "breathing only")
	source.release(InputActions.HEAVY)
	await step(3)
	render()
	assert_eq(kael.shown_clip(), &"kael_gs_hc")
	assert_gte(kael.shown_frame(), float(release.charge_skip_frames))


func test_the_sever_clip_follows_the_frame_of_the_player(hz: int = use_parameters(RATES)) -> void:
	await setup_manual(hz)
	var victim: DummyActor = DummyActor.create(player.config)
	victim.position = Vector3(0.0, 0.0, -2.0)
	victim.is_broken_now = true
	add_child_autofree(victim)
	director.add_actor(victim)
	await step(2)
	source.press(InputActions.SEVER)
	await step(2)
	var last: float = -1.0
	var seen: int = 0
	while player.current_state() == Player.STATE_SEVER and seen < 1000:
		render()
		seen += 1
		assert_eq(kael.shown_clip(), KaelClips.SEVER)
		assert_between(kael.shown_frame(), player.sever_frame() - 1.01, player.sever_frame() + 0.01)
		assert_gte(kael.shown_frame(), last)
		last = kael.shown_frame()
		await step()
	assert_gt(last, 70.0)


func test_a_long_plunge_holds_its_frame_until_the_ground(hz: int = use_parameters(RATES)) -> void:
	await setup_manual(hz)
	player.teleport(Transform3D(Basis.IDENTITY, Vector3(0.0, 14.0, 0.0)))
	await step()
	source.press(InputActions.HEAVY)
	var last: float = 0.0
	var waited: int = 0
	for i: int in 70 * hz / 60:
		await step()
		render()
		if kael.shown_clip() != &"kael_gs_ah":
			continue
		assert_gte(kael.shown_frame(), last)
		waited += 1 if player.runner.is_waiting_for_ground() and kael.shown_frame() == last else 0
		last = kael.shown_frame()
	assert_gt(waited, 3)
	assert_gt(last, 30.0, "goes on after the landing")
