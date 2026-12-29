extends GutTest
## The tuning data against the rules of the design documents.

const CONFIG: FeedbackConfig = preload("res://data/combat/feedback/feedback_config.tres")
const TELEGRAPH: TelegraphConfig = preload("res://data/combat/feedback/telegraph_config.tres")
const BANK: SoundBank = preload("res://data/audio/sound_bank.tres")
const COMMON_HITS: Array[StringName] = [&"light", &"heavy", &"aerial", &"guard", &"player_hit"]
const PLAYER_SHADERS: Array[String] = ["impact_streaks", "impact_core", "hit_flash", "weapon_glint"]


func _profile(id: String) -> ImpactFeedbackData:
	return load("res://data/combat/feedback/feedback_%s.tres" % id)


func test_camera_follows_the_table_of_combat_design_6_2() -> void:
	assert_eq(_profile("light").camera_kick_deg, Vector2.ZERO)
	assert_between(_profile("heavy").camera_kick_deg.length(), 0.5, 1.5)
	assert_gt(_profile("launcher").camera_kick_deg.x, 0.5)
	assert_almost_eq(_profile("parry").camera_zoom, 0.04, 0.0001)


func test_heavier_hits_have_fewer_and_longer_streaks() -> void:
	var light: ImpactStyle = CONFIG.styles[&"light"]
	for id: StringName in [&"heavy", &"finisher", &"launcher"]:
		var heavy: ImpactStyle = CONFIG.styles[id]
		assert_lt(heavy.streaks, light.streaks, id)
		assert_gt(heavy.streak_length_m, light.streak_length_m * 2.0, id)
		assert_gt(heavy.dust_radius_m, 0.0, id)
	assert_eq(light.dust_radius_m, 0.0)


func test_impact_frame_of_hits_lasts_1_to_3_frames() -> void:
	for id: StringName in CONFIG.styles:
		var style: ImpactStyle = CONFIG.styles[id]
		if style.core in [ImpactStyle.Core.SLASH, ImpactStyle.Core.SHIELD_EDGE]:
			assert_between(style.core_frames, 1.0, 3.0, id)


## The bow around Kael runs out exactly when the attacker is fast again.
func test_the_perfect_dodge_shows_how_long_the_slow_lasts() -> void:
	var defense: DefenseConfig = load("res://data/combat/defense_config.tres")
	assert_eq(CONFIG.styles[&"perfect_dodge"].core_frames, defense.perfect_dodge_slow_frames)


func test_effects_stay_below_the_brightness_of_telegraphs() -> void:
	for id: String in PLAYER_SHADERS:
		var shader: Shader = load("res://assets/vfx/%s.gdshader" % id)
		# The headless renderer reports no defaults, so the text has to do.
		var found: RegExMatch = RegEx.create_from_string("uniform float brightness = ([0-9.]+)").search(shader.code)
		assert_between(found.get_string(1).to_float(), 0.1, 0.6, id)


func test_reserved_colours_are_not_used_by_effects() -> void:
	for profile: String in ["light", "heavy", "aerial", "launcher", "finisher", "guard", "guard_break", "parry", "perfect_dodge", "player_hit",
			"charge_low", "charge_full", "plunge_land", "sever_start", "sever_hit", "absorb", "shield", "shield_break"]:
		var color: Color = _profile(profile).spark_color
		for danger: Color in TELEGRAPH.colors.values():
			var distance: float = Vector3(color.r - danger.r, color.g - danger.g, color.b - danger.b).length()
			assert_gt(distance, 0.2, profile)


func test_sounds_are_complete() -> void:
	for id: StringName in BANK.events:
		var event: SoundEvent = BANK.find(id)
		assert_gt(event.streams.size(), 0, id)
		assert_does_not_have(event.streams, null, id)
		assert_gt(AudioServer.get_bus_index(event.bus), 0, id)
		assert_lte(event.volume_db, 0.0, id)
	for id: StringName in COMMON_HITS:
		assert_gte(BANK.find(id).streams.size(), 4, id)


func test_every_sound_named_in_the_config_exists() -> void:
	var ids: Array = CONFIG.telegraphs.values()
	ids.append_array([CONFIG.swing_light, CONFIG.swing_heavy, CONFIG.swing_aerial, CONFIG.enemy_death,
			CONFIG.dash, CONFIG.jump, CONFIG.land, CONFIG.guard_up, CONFIG.rank_up])
	for id: StringName in ids:
		assert_not_null(BANK.find(id), id)
	for id: StringName in CONFIG.telegraphs.values():
		assert_eq(BANK.find(id).bus, &"Telegraph")
	assert_eq(CONFIG.telegraphs.size(), 4)


func test_swings_by_weight() -> void:
	var action := ActionData.new()
	assert_eq(CONFIG.swing_for(action), &"", "no hits, no swing")
	var hit := HitData.new()
	action.hits = [hit]
	hit.stagger = 8.0
	assert_eq(CONFIG.swing_for(action), &"swing_light")
	hit.stagger = 20.0
	assert_eq(CONFIG.swing_for(action), &"swing_heavy")
	action.is_air = true
	assert_eq(CONFIG.swing_for(action), &"swing_aerial")


func test_buses_and_ducking() -> void:
	for bus: String in ["Master", "Music", "SFX", "Voice", "UI", "Telegraph"]:
		assert_gte(AudioServer.get_bus_index(bus), 0, bus)
	var effects: int = AudioServer.get_bus_index("SFX")
	var duck: AudioEffectCompressor = AudioServer.get_bus_effect(effects, 0)
	assert_eq(duck.sidechain, &"Telegraph")
	assert_gt(AudioServer.get_bus_index("Telegraph"), effects, "buses are mixed from last to first")
	assert_true(AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter)
