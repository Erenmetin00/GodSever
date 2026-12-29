extends "res://tests/integration/feedback/feedback_test_case.gd"
## Charge, Sever, plunge, absorbed hits, shields and ranks.

const DEFIANCE: DefianceConfig = preload("res://data/combat/style/defiance_config.tres")
const NEW_IDS: Array[StringName] = [
	&"charge_low", &"charge_full", &"plunge_land", &"sever_start", &"sever_hit", &"absorb", &"shield", &"shield_break"]


func test_every_new_profile_is_complete() -> void:
	for id: StringName in NEW_IDS:
		var data: ImpactFeedbackData = profile(id)
		assert_eq(data.sound, id)
		assert_not_null(sounds.bank.find(id), id)
		assert_not_null(CONFIG.styles.get(id), id)
		assert_gt(data.rumble_frames, 0.0, id)
	assert_not_null(sounds.bank.find(CONFIG.rank_up))


func test_each_charge_level_is_heard_and_felt_and_the_second_one_more() -> void:
	player.emit_signal(&"charge_level_reached", 1)
	render()
	assert_eq(sounds.playing_voices(&"charge_low"), 1)
	assert_eq(impacts.active_count(), 1)
	player.emit_signal(&"charge_level_reached", 2)
	render()
	assert_eq(sounds.playing_voices(&"charge_full"), 1)
	assert_eq(rumbles.size(), 2)
	assert_gt(rumbles[1][1] as float, rumbles[0][1] as float)
	for wrong: int in [0, 3, -1]:
		player.emit_signal(&"charge_level_reached", wrong)
	assert_eq(impacts.active_count(), 2)


func test_sever_draws_in_and_then_strikes() -> void:
	player.emit_signal(&"sever_started", enemy)
	render()
	assert_eq(sounds.playing_voices(&"sever_start"), 1)
	assert_lt(fov(), 69.0)
	player.emit_signal(&"sever_ended", false)
	assert_eq(sounds.playing_voices(&"sever_hit"), 0, "stopped: no strike")
	rumbles.clear()
	director.context.severed.emit(player, enemy)
	render()
	assert_eq(sounds.playing_voices(&"sever_hit"), 1)
	assert_eq(rumbles.size(), 1)
	assert_eq(rumbles[0][2], 1.0, "Combat Design 6.2: strong")
	assert_ne(kick(), Vector3.ZERO)
	assert_gt((enemy.get_node("Visual/Body") as MeshInstance3D).get_instance_shader_parameter(&"flash") as float, 0.5)


func test_the_zoom_of_a_sever_lasts_until_the_strike() -> void:
	assert_gte(CONFIG.zoom_frames_of(profile("sever_start")), 45.0)
	assert_eq(CONFIG.zoom_frames_of(profile("parry")), CONFIG.zoom_frames)


func test_a_sever_stays_quiet_about_a_victim_that_is_gone() -> void:
	var gone: CombatActor = add_actor(CombatActor.Team.ENEMY, Vector3.ONE)
	gone.free()
	player.emit_signal(&"sever_started", null)
	assert_eq(impacts.active_count(), 0)


func test_a_plunge_lands_heavily_without_a_target() -> void:
	player.emit_signal(&"landed")
	assert_eq(sounds.playing_voices(&"land"), 1)
	assert_eq(impacts.active_count(), 0)
	var plunge: ActionData = attack(14)
	plunge.is_plunge = true
	player.runner.request(plunge)
	player.emit_signal(&"landed")
	render()
	assert_eq(sounds.playing_voices(&"plunge_land"), 1)
	assert_eq(sounds.playing_voices(&"land"), 1, "not both")
	assert_eq(impacts.active_count(), 1)
	assert_eq(rumbles.size(), 1)


func test_an_absorbed_hit_is_not_a_hit_on_kael() -> void:
	var event: HitEvent = hit_event(O.HIT, "heavy", enemy, player)
	event.result.was_absorbed = true
	resolve(event)
	assert_eq(sounds.playing_voices(&"absorb"), 1)
	assert_eq(sounds.playing_voices(&"player_hit"), 0)


func test_shields_sound_different_from_kaels_guard_and_break_loudly() -> void:
	var event: HitEvent = hit_event(O.GUARDED, "heavy")
	event.result.guard_damage = 20.0
	assert_eq(CONFIG.profile_for(event, false).sound, &"shield")
	event.result.reaction = HitData.Reaction.GUARD_BREAK
	assert_eq(CONFIG.profile_for(event, false).sound, &"shield_break")
	event.result.reaction = HitData.Reaction.NONE
	event.result.outcome = O.GUARD_BROKEN
	assert_eq(CONFIG.profile_for(event, false).sound, &"shield_break")
	event.result.guard_damage = 0.0
	assert_eq(CONFIG.profile_for(event, true).sound, &"guard_break")


func test_a_new_rank_is_heard_and_a_lost_one_is_not() -> void:
	var style := Defiance.new(DEFIANCE)
	feedback.bind_defiance(style)
	style._set_points(160.0)
	assert_eq(sounds.playing_voices(&"rank_up"), 1)
	feedback.bind_defiance(null)
	style._set_points(0.0)
	assert_eq(style.rank_changed.get_connections().size(), 0)


func test_a_lost_rank_is_silent() -> void:
	var style := Defiance.new(DEFIANCE)
	style._set_points(400.0)
	feedback.bind_defiance(style)
	style._set_points(200.0)
	assert_eq(sounds.playing_voices(&"rank_up"), 0)


func test_binding_again_connects_once_and_unbind_leaves_nothing() -> void:
	feedback.bind(director.context, rig, player)
	assert_eq(player.get_signal_connection_list(&"charge_level_reached").size(), 1)
	feedback.unbind()
	assert_eq(player.get_signal_connection_list(&"charge_level_reached").size(), 0)
	assert_eq(director.context.severed.get_connections().size(), 0)
