extends GutTest
## Applies hand-made contacts; finding them is the scanner's job.

var director: CombatDirector
var kael: PlainActor
var foe: PlainActor


func before_each() -> void:
	director = CombatDirector.new()
	director.defense_config = load("res://data/combat/defense_config.tres")
	add_child_autofree(director)
	director.set_physics_process(false)
	kael = _actor(CombatActor.Team.PLAYER, 1000.0)
	foe = _actor(CombatActor.Team.ENEMY, 180.0, 10.0)


func _actor(team: CombatActor.Team, health: float, poise: float = 0.0) -> PlainActor:
	var actor: PlainActor = PlainActor.create(team, health, poise)
	add_child_autofree(actor)
	director.add_actor(actor)
	return actor


func _event(attacker: CombatActor, defender: CombatActor, power: float, stagger: float) -> HitEvent:
	var event := HitEvent.new()
	event.attacker = attacker
	event.defender = defender
	event.request = HitRequest.new()
	event.request.hit = HitData.new()
	event.request.hit.power = power
	event.request.hit.stagger = stagger
	return event


func _hit(events: Array[HitEvent]) -> void:
	director._resolve(events)
	for event: HitEvent in events:
		director._apply(event)


func test_trade_hurts_both() -> void:
	_hit([_event(kael, foe, 40.0, 8.0), _event(foe, kael, 60.0, 5.0)])
	assert_eq(foe.health.current, 140.0)
	assert_eq(kael.health.current, 940.0)


func test_a_killing_blow_does_not_undo_a_trade() -> void:
	_hit([_event(kael, foe, 500.0, 8.0), _event(foe, kael, 60.0, 5.0)])
	assert_true(foe.is_dead())
	assert_eq(kael.health.current, 940.0)


func test_poise_holds_the_first_hit_and_breaks_on_the_second() -> void:
	var first: HitEvent = _event(kael, foe, 10.0, 8.0)
	_hit([first])
	assert_eq(foe.reactions.size(), 0)
	assert_eq(first.result.reaction_frames, 0.0, "no reaction has no length")
	_hit([_event(kael, foe, 10.0, 8.0)])
	assert_eq(foe.reactions, [HitData.Reaction.FLINCH] as Array[HitData.Reaction])


func test_armour_keeps_poise_from_breaking_unseen() -> void:
	foe.defense.set_armour(HitData.Reaction.FLINCH)
	watch_signals(foe.poise)
	_hit([_event(kael, foe, 10.0, 20.0)])
	assert_signal_not_emitted(foe.poise, "broken")
	assert_eq(foe.reactions.size(), 0)


func test_hitstop_freezes_both_from_the_next_tick() -> void:
	_hit([_event(kael, foe, 10.0, 1.0)])
	for actor: CombatActor in [kael, foe] as Array[CombatActor]:
		var frozen: int = 0
		while is_zero_approx(actor.clock.advance()):
			frozen += 1
		assert_eq(frozen, 3)


func test_hitstop_setting_scales_to_nothing() -> void:
	director.context.hitstop_scale = 0.0
	_hit([_event(kael, foe, 10.0, 1.0)])
	assert_false(kael.clock.is_in_hitstop())


func test_leaving_actor_is_forgotten() -> void:
	director.remove_actor(foe)
	assert_eq(director.context.opponents_of(kael).size(), 0)
	assert_null(foe.context)


func test_a_removed_actor_leaves_nothing_behind_and_may_return() -> void:
	director.context.tokens.acquire(foe)
	director.remove_actor(foe)
	assert_eq(director.context.tokens.count(), 0)
	director.add_actor(foe)
	assert_eq(foe.tree_exiting.get_connections().filter(
			func(c: Dictionary) -> bool: return (c.callable as Callable).get_object() == director).size(), 1)
	assert_eq(get_errors().size(), 0)
