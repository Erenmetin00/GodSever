extends "res://tests/integration/feedback/feedback_test_case.gd"


func test_every_outcome_uses_its_profile() -> void:
	var cases: Array[Array] = [
		[O.HIT, "heavy", &"heavy"], [O.HIT, "launcher", &"launcher"], [O.HIT, "", &"light"],
		[O.GUARDED, "heavy", &"guard"], [O.GUARD_BROKEN, "heavy", &"guard_break"],
		[O.PERFECT_PARRY, "heavy", &"parry"], [O.PERFECT_DODGE, "heavy", &"perfect_dodge"],
	]
	for case: Array in cases:
		var event: HitEvent = hit_event(case[0], case[1])
		assert_eq(CONFIG.profile_for(event, false).sound, case[2], str(case))
		resolve(event)
		assert_eq(sounds.playing_voices(case[2]), 1, str(case))
	assert_eq(CONFIG.profile_for(hit_event(O.HIT, "heavy"), true).sound, &"player_hit")


func test_dodged_and_ignored_are_silent() -> void:
	for outcome: HitResult.Outcome in [O.DODGED, O.IGNORED]:
		resolve(hit_event(outcome, "heavy"))
	render()
	assert_eq(impacts.active_count(), 0)
	assert_eq(kick(), Vector3.ZERO)
	assert_eq(rumbles.size(), 0)
	assert_eq(sounds.playing_voices(&"heavy"), 0)


func test_every_profile_has_a_sound_and_a_style() -> void:
	for id: String in ["light", "heavy", "aerial", "launcher", "finisher", "guard", "guard_break", "parry", "perfect_dodge", "player_hit"]:
		var data: ImpactFeedbackData = profile(id)
		assert_eq(data.sound, StringName(id))
		assert_not_null(sounds.bank.find(data.sound), id)
		assert_not_null(CONFIG.styles.get(data.sound), id)
		assert_gt(data.rumble_frames, 0.0, id)


func test_a_heavy_hit_kicks_and_a_light_one_does_not() -> void:
	resolve(hit_event(O.HIT, "light"))
	render()
	assert_eq(kick(), Vector3.ZERO)
	resolve(hit_event(O.HIT, "heavy"))
	render()
	assert_lt(kick().x, -0.005, "down with the blow")
	assert_lt(kick().y, -0.005, "to the right, where the weapon goes")


func test_the_kick_follows_the_side_of_the_swing() -> void:
	var event: HitEvent = hit_event(O.HIT, "heavy")
	event.direction = Vector3.LEFT
	resolve(event)
	render()
	assert_gt(kick().y, 0.005)


func test_a_launcher_kicks_up_and_a_parry_zooms() -> void:
	resolve(hit_event(O.HIT, "launcher"))
	render()
	assert_gt(kick().x, 0.01)
	rig.snap()
	resolve(hit_event(O.PERFECT_PARRY, "heavy", enemy, player))
	render()
	assert_almost_eq(fov(), 70.0 * 0.96, 0.05)


func test_several_targets_move_camera_and_gamepad_once_with_the_strongest() -> void:
	var others: Array[CombatActor] = [enemy]
	for index: int in 3:
		others.append(add_actor(CombatActor.Team.ENEMY, Vector3(index - 1.0, 0.0, -2.5)))
	for index: int in others.size():
		resolve(hit_event(O.HIT, "heavy" if index == 1 else "light", player, others[index]))
	render()
	assert_eq(impacts.active_count(), 4, "sparks per target")
	assert_eq(rumbles.size(), 1)
	assert_almost_eq(rumbles[0][2] as float, profile("heavy").rumble_strong, 0.001)
	assert_eq(sounds.playing_voices(&"light"), 1, "one swing, one sound")
	render()
	assert_eq(rumbles.size(), 1, "not repeated in the next frame")


func test_later_hits_of_an_action_move_neither_camera_nor_gamepad() -> void:
	var event: HitEvent = hit_event(O.HIT, "heavy")
	event.request.is_later_hit = true
	resolve(event)
	render()
	assert_eq(kick(), Vector3.ZERO)
	assert_eq(rumbles.size(), 0)
	assert_eq(impacts.active_count(), 1)


func test_contacts_of_others_do_not_move_the_camera() -> void:
	var third: CombatActor = add_actor(CombatActor.Team.ENEMY, Vector3(4.0, 0.0, 0.0))
	resolve(hit_event(O.HIT, "heavy", enemy, third))
	render()
	assert_eq(kick(), Vector3.ZERO)
	assert_eq(rumbles.size(), 0)


func test_zero_percent_is_nothing() -> void:
	feedback.settings.camera_motion = 0.0
	feedback.settings.flashes = 0.0
	feedback.settings.rumble = 0.0
	feedback.settings.sound = 0.0
	resolve(hit_event(O.HIT, "finisher"))
	resolve(hit_event(O.PERFECT_PARRY, "heavy", enemy, player))
	enemy.runner.request(attack(30, HitData.AttackClass.CRUSHING))
	render()
	assert_eq(kick(), Vector3.ZERO)
	assert_eq(fov(), 70.0)
	assert_eq(rumbles.size(), 0)
	for id: StringName in sounds.bank.events:
		assert_eq(sounds.playing_voices(id), 0, id)
	for actor: CombatActor in [player, enemy]:
		assert_null((actor.get_node("Visual/Body") as MeshInstance3D).material_overlay, "no flash")
	for view: ImpactView in impacts.get_children():
		assert_false(view.visible and (view.get_node("Core") as Node3D).visible, "no bright impact frame")


func test_half_settings_are_half() -> void:
	feedback.settings.camera_motion = 0.5
	feedback.settings.rumble = 0.5
	resolve(hit_event(O.PERFECT_PARRY, "heavy", enemy, player))
	render()
	assert_almost_eq(fov(), 70.0 * 0.98, 0.05)
	assert_almost_eq(rumbles[0][2] as float, profile("parry").rumble_strong * 0.5, 0.001)


func test_rumble_only_with_a_gamepad() -> void:
	gamepad = -1
	resolve(hit_event(O.HIT, "heavy"))
	render()
	assert_eq(rumbles.size(), 0)
	feedback.rumble_device_provider = Callable()
	resolve(hit_event(O.HIT, "heavy"))
	render()
	assert_eq(rumbles.size(), 0)


func test_the_pool_never_grows() -> void:
	for index: int in 40:
		resolve(hit_event(O.HIT, "light"))
	assert_eq(impacts.get_child_count(), impacts.capacity)
	assert_eq(impacts.active_count(), impacts.capacity)
	for frame: int in 60:
		for view: ImpactView in impacts.get_children():
			if view.remaining() > 0.0:
				view._process(DELTA)
	assert_eq(impacts.active_count(), 0, "all effects end")


func test_bright_flashes_are_limited_per_second() -> void:
	var bright: int = 0
	for hit: int in 12:
		resolve(hit_event(O.HIT, "heavy"))
		var shown: float = (enemy.get_node("Visual/Body") as MeshInstance3D).get_instance_shader_parameter(&"flash")
		if shown > 0.5:
			bright += 1
		feedback._process(1.0 / 13.0)
	assert_eq(bright, 3)


func test_enemy_actions_sound_and_player_actions_do_not_telegraph() -> void:
	enemy.runner.request(attack(30, HitData.AttackClass.UNPARRYABLE))
	assert_eq(sounds.playing_voices(&"telegraph_unparryable"), 1)
	player.runner.request(attack(30, HitData.AttackClass.CRUSHING))
	assert_eq(sounds.playing_voices(&"telegraph_crushing"), 0)


func test_the_swing_meets_the_first_active_frame() -> void:
	player.runner.request(attack(20))
	var lead: float = sounds.bank.find(&"swing_heavy").lead_frames
	for frame: int in 20:
		feedback._process(DELTA)
		assert_eq(sounds.playing_voices(&"swing_heavy"), 1 if player.runner.elapsed >= 20.0 - lead else 0, str(frame))
		player.runner.advance(1.0)


func test_a_cancelled_action_has_no_swing() -> void:
	player.runner.request(attack(20))
	player.runner.cancel()
	for frame: int in 30:
		feedback._process(DELTA)
	assert_eq(sounds.playing_voices(&"swing_heavy"), 0)


func test_movement_signals_make_sounds() -> void:
	player.emit_signal(&"jumped", false)
	player.emit_signal(&"landed")
	player.emit_signal(&"dash_started", true)
	player.emit_signal(&"state_changed", &"grounded", &"guard")
	for id: StringName in [&"jump", &"land", &"dash", &"guard_up"]:
		assert_eq(sounds.playing_voices(id), 1, id)


func test_works_without_camera_listener_views_and_gamepad() -> void:
	var bare: CombatActor = add_actor(CombatActor.Team.ENEMY, Vector3.ONE, false)
	feedback.rumble_output = Callable()
	feedback.bind(director.context, null, null)
	resolve(hit_event(O.HIT, "finisher", player, bare))
	resolve(hit_event(O.GUARDED, "finisher", bare, player))
	bare.runner.request(attack())
	feedback._process(DELTA)
	assert_eq(impacts.active_count(), 2)


func test_survives_actors_that_leave() -> void:
	enemy.runner.request(attack(30, HitData.AttackClass.CLASH))
	resolve(hit_event(O.HIT, "heavy"))
	enemy.free()
	assert_does_not_have(director.context.actors, null)
	render()
	await wait_process_frames(2)
	var bound: Array[Node] = feedback.find_children("*", "TelegraphView", false, false).filter(
			func(node: Node) -> bool: return (node as TelegraphView).shown_actor() != null)
	assert_eq(bound.size(), 0)
	rig.free()
	player.runner.request(attack())
	player.free()
	feedback._process(DELTA)
	assert_true(is_instance_valid(feedback))


func test_enemy_death_is_heard_once() -> void:
	enemy.died.emit()
	assert_eq(sounds.playing_voices(&"levy_death"), 1)


func test_unbind_and_free_leave_no_connections() -> void:
	feedback.bind(director.context, rig, player)
	assert_eq(director.context.hit_resolved.get_connections().size(), 1, "bound twice, connected once")
	assert_eq(enemy.died.get_connections().size(), 1)
	feedback.unbind()
	assert_eq(director.context.hit_resolved.get_connections().size(), 0)
	assert_eq(enemy.died.get_connections().size(), 0)
	assert_eq(player.get_signal_connection_list(&"landed").size(), 0)


func test_the_impact_frame_ends_with_its_own_time() -> void:
	resolve(hit_event(O.HIT, "heavy"))
	var view: ImpactView = impacts.get_children().filter(func(one: ImpactView) -> bool: return one.visible)[0]
	var core: MeshInstance3D = view.get_node("Core")
	var shown: int = 0
	for frame: int in 40:
		view._process(DELTA)
		if view.visible and core.visible:
			shown += 1
	assert_eq(shown, roundi(CONFIG.styles[&"heavy"].core_frames))
	assert_false(view.visible)


func test_shaders_are_warmed_up_and_the_helper_leaves() -> void:
	var warmup: ShaderWarmup = feedback.get_node("ShaderWarmup")
	assert_eq(warmup.materials.size(), 6)
	for frame: int in ShaderWarmup.FRAMES:
		warmup._process(DELTA)
	assert_true(warmup.is_queued_for_deletion())


func test_an_arriving_enemy_makes_no_new_telegraph() -> void:
	var views: Callable = func() -> int:
		return feedback.get_children().filter(func(node: Node) -> bool: return node is TelegraphView).size()
	var before: int = views.call()
	for i: int in 5:
		director.context.actor_removed.emit(enemy)
		director.context.actor_added.emit(enemy)
	assert_eq(views.call(), before)
	assert_gte(before, CONFIG.spare_telegraphs)
