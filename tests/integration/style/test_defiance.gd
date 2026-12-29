extends "res://tests/integration/style/style_test_case.gd"

const FIRM := ActionData.Commitment.FIRM
const GREATSWORD: String = "res://data/weapons/greatsword/attack_gs_%s.tres"

var style: Defiance


func before_each() -> void:
	super()
	style = Defiance.new(CONFIG)
	style.bind(director.context, player)


func _reach(value: float) -> void:
	style._set_points(value)
	style._hold_frames = 0.0


func test_the_table_of_combat_design_10() -> void:
	var rows: Array[Array] = [
		[&"bound", 0, 0, 1.0], [&"restless", 150, 10, 1.1], [&"defiant", 350, 15, 1.2],
		[&"unchained", 600, 20, 1.3], [&"heretic", 900, 28, 1.4], [&"godsever", 1300, 36, 1.5],
	]
	assert_eq(CONFIG.ranks.size(), rows.size())
	for index: int in rows.size():
		var rank: DefianceRank = CONFIG.ranks[index]
		assert_eq([rank.id, int(rank.points), int(rank.decay_per_second)], rows[index].slice(0, 3))
		assert_almost_eq(rank.ichor_mult, rows[index][3] as float, 0.0001)
		assert_eq(CONFIG.index_of(rank.id), index)
	var points: Dictionary[StringName, int] = {
		&"light": 10, &"heavy": 20, &"launcher": 25, &"aerial": 15, &"weapon_art": 30, &"essence": 35,
		&"switch_in": 30, &"perfect_dodge": 40, &"perfect_parry": 50, &"sever": 60, &"resonance": 50,
	}
	for kind: StringName in points:
		assert_eq(int(CONFIG.points[kind]), points[kind], kind)
	assert_eq(CONFIG.points.size(), points.size())


func test_the_real_attacks_have_the_right_kind() -> void:
	var kinds: Dictionary[String, StringName] = {
		"l1": &"light", "l2": &"light", "l3": &"light", "l4": &"heavy", "h": &"heavy", "bh": &"launcher",
		"dl": &"light", "al1": &"aerial", "al2": &"aerial", "al3": &"aerial",
	}
	for slot: String in kinds:
		assert_eq(CONFIG.kind_of(load(GREATSWORD % slot) as ActionData), kinds[slot], slot)
	assert_eq(CONFIG.kind_of(attack(&"gs_wa", ActionData.Commitment.COMMIT)), &"weapon_art")
	assert_eq(CONFIG.kind_of(attack(&"tb_sw", FIRM)), &"switch_in")


func test_an_action_counts_once_when_it_connects() -> void:
	start(player, attack(&"gs_l1"))
	assert_eq(style.points, 0.0, "a miss gives nothing")
	for hit: int in 4:
		contact(player, enemy)
	assert_almost_eq(style.points, 10.0, 0.001)
	start(player, attack(&"gs_h", FIRM))
	contact(player, enemy, O.GUARDED)
	assert_almost_eq(style.points, 30.0, 0.001, "a shield is a contact too")


func test_dodged_ignored_and_derived_hits_give_nothing() -> void:
	start(player, attack(&"gs_l1"))
	for outcome: HitResult.Outcome in [O.DODGED, O.IGNORED, O.PERFECT_DODGE]:
		contact(player, enemy, outcome)
	assert_eq(style.points, 0.0)
	var event := HitEvent.new()
	event.attacker = player
	event.defender = enemy
	event.action = player.runner.action
	event.request = HitRequest.new()
	event.request.hit = HitData.new()
	event.request.hit.flags = HitData.FLAG_DERIVED
	event.result = HitResult.new()
	event.result.outcome = O.HIT
	director.context.hit_resolved.emit(event)
	assert_eq(style.points, 0.0)


func test_freshness_falls_with_repetition() -> void:
	var gains: Array[float] = []
	style.rewarded.connect(func(_id: StringName, gain: float, _share: float) -> void: gains.append(snappedf(gain, 0.01)))
	for time: int in 5:
		strike(&"gs_h", FIRM)
	assert_eq(gains, [20.0, 12.0, 6.0, 2.0, 2.0] as Array[float])


func test_only_the_last_8_actions_count_for_freshness() -> void:
	strike(&"gs_h", FIRM)
	for other: int in 7:
		strike(StringName("gs_x%d" % other))
	watch_signals(style)
	strike(&"gs_h", FIRM)
	assert_signal_emitted_with_parameters(style, "rewarded", [&"gs_h", 20.0, 1.0])
	for other: int in 6:
		strike(StringName("gs_y%d" % other))
	strike(&"gs_h", FIRM)
	assert_almost_eq(get_signal_parameters(style, "rewarded")[2] as float, 0.6, 0.0001)


func test_success_of_defence_and_sever() -> void:
	threaten(O.PERFECT_DODGE)
	assert_almost_eq(style.points, 40.0, 0.001)
	threaten(O.PERFECT_PARRY)
	assert_almost_eq(style.points, 90.0, 0.001)
	director.context.severed.emit(player, enemy)
	assert_almost_eq(style.points, 150.0, 0.001)
	director.context.severed.emit(enemy, player)
	assert_almost_eq(style.points, 150.0, 0.001)


## K-23: per attack, not per negated hit.
func test_an_attack_with_several_hits_is_answered_once() -> void:
	start(enemy, attack(&"levy_cut"))
	for hit: int in 3:
		contact(enemy, player, O.PERFECT_PARRY)
	contact(enemy, player, O.PERFECT_DODGE)
	assert_almost_eq(style.points, 50.0, 0.001)
	start(enemy, attack(&"levy_cut"))
	contact(enemy, player, O.PERFECT_PARRY)
	assert_almost_eq(style.points, 80.0, 0.001, "the next attack counts, less fresh")


func test_two_enemies_are_two_attacks() -> void:
	var second: CombatActor = add_actor(CombatActor.Team.ENEMY, Vector3(2.0, 0.0, 0.0))
	for attacker: CombatActor in [enemy, second]:
		start(attacker, attack(&"levy_cut"))
	for attacker: CombatActor in [enemy, second]:
		contact(attacker, player, O.PERFECT_DODGE)
	assert_almost_eq(style.points, 64.0, 0.001)


func test_being_hit_drops_one_rank_to_its_threshold() -> void:
	for case: Array in [[1450.0, 900.0], [700.0, 350.0], [200.0, 0.0], [100.0, 0.0], [0.0, 0.0]]:
		_reach(case[0])
		threaten(O.HIT)
		assert_eq(style.points, case[1] as float, str(case))
	_reach(700.0)
	threaten(O.GUARD_BROKEN)
	assert_eq(style.points, 350.0, "a broken guard is a hit")


func test_guarding_dodging_and_absorbing_change_nothing() -> void:
	_reach(700.0)
	for outcome: HitResult.Outcome in [O.GUARDED, O.DODGED, O.IGNORED]:
		threaten(outcome)
	assert_eq(style.points, 700.0)
	start(enemy, attack(&"levy_cut"))
	var event: HitEvent = contact(enemy, player, O.GUARDED)
	event.result.outcome = O.HIT
	event.result.was_absorbed = true
	director.context.hit_resolved.emit(event)
	assert_eq(style.points, 700.0)


func test_decay_by_rank(p: Array = use_parameters([[200.0, 10.0], [400.0, 15.0], [700.0, 20.0], [1000.0, 28.0], [1450.0, 36.0], [100.0, 0.0]])) -> void:
	_reach(p[0])
	for tick: int in 120:
		style.tick(0.5)
	assert_almost_eq(style.points, (p[0] as float) - (p[1] as float), 0.01, "one second at 120 Hz")


func test_no_decay_while_nobody_is_attackable() -> void:
	var states: Dictionary[String, Callable] = {
		"invulnerable": func(on: bool) -> void: enemy.defense.set_invulnerable(on),
		"far away": func(on: bool) -> void: enemy.global_position.z = -30.0 if on else -2.0,
		"dead": func(on: bool) -> void: enemy.health.current = 0.0 if on else 1000.0,
	}
	for state: String in states:
		_reach(400.0)
		states[state].call(true)
		assert_false(style.has_opponent(), state)
		style.tick(60.0)
		assert_eq(style.points, 400.0, state)
		states[state].call(false)
		style.tick(60.0)
		assert_almost_eq(style.points, 385.0, 0.01, state)
	enemy.free()
	style.tick(60.0)
	assert_almost_eq(style.points, 385.0, 0.01, "nobody left")


func test_a_rank_that_was_just_reached_does_not_flicker() -> void:
	watch_signals(style)
	_reach(145.0)
	strike(&"gs_h", FIRM)
	assert_eq(style.rank(), 1)
	for tick: int in 119:
		style.tick(1.0)
	assert_eq(style.rank(), 1)
	assert_almost_eq(style.points, 150.0, 0.001)
	for tick: int in 3:
		style.tick(1.0)
	assert_eq(style.rank(), 0)
	assert_signal_emit_count(style, "rank_changed", 2)
	_reach(145.0)
	strike(&"gs_l1")
	threaten(O.HIT)
	assert_eq(style.rank(), 0, "a hit does not wait")


func test_points_have_a_limit() -> void:
	_reach(CONFIG.max_points - 5.0)
	strike(&"gs_h", FIRM)
	assert_eq(style.points, CONFIG.max_points)
	assert_eq(style.progress(), 1.0)


func test_progress_ichor_and_best_rank() -> void:
	_reach(250.0)
	assert_almost_eq(style.progress(), 0.5, 0.001)
	assert_almost_eq(style.ichor_mult(), 1.1, 0.001)
	_reach(1300.0)
	style.reset()
	assert_eq([style.points, style.rank(), style.best_rank], [0.0, 0, 5])


## Mashing one string must not carry a player to the top; varied play must.
func test_variety_beats_mashing() -> void:
	var string: Array[StringName] = [&"gs_l1", &"gs_l2", &"gs_l3", &"gs_l4"]
	for second: int in 60:
		for id: StringName in string:
			strike(id, FIRM if id == &"gs_l4" else ActionData.Commitment.FREE)
			for tick: int in 31:
				style.tick(1.0)
	assert_lte(style.best_rank, 2, "a whole string takes about 2 s")


func test_unbind_and_freed_actors() -> void:
	start(enemy, attack(&"levy_cut"))
	contact(enemy, player, O.PERFECT_PARRY)
	enemy.free()
	assert_true(style._answered.is_empty())
	style.bind(director.context, player)
	assert_eq(director.context.hit_resolved.get_connections().size(), 1)
	player.free()
	assert_false(style.has_opponent())
	style.unbind()
	assert_eq(director.context.hit_resolved.get_connections().size(), 0)


func test_never_touches_the_fight() -> void:
	var before: Array = [enemy.health.current, player.health.current, enemy.clock.current_scale(), director.context.random.state]
	for time: int in 30:
		strike(&"gs_h", FIRM)
		threaten(O.PERFECT_DODGE)
		style.tick(1.0)
	assert_eq([enemy.health.current, player.health.current, enemy.clock.current_scale(), director.context.random.state], before)
