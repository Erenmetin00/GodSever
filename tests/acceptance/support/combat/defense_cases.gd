extends GutTest
## Acceptance of the defensive timers, Combat Design 7.2, 7.3 and 7.5 rule 4. Subclasses make the component.

const O := HitResult.Outcome
const RATES: Array[int] = [1, 2]


func make_component() -> DefenseComponent:
	return DefenseComponent.new()


func measure(ticks: int) -> DefenseMeasures:
	var component: DefenseComponent = make_component()
	add_child_autofree(component)
	return DefenseMeasures.create(component, load("res://data/combat/defense_config.tres") as DefenseConfig, ticks)


func after_each() -> void:
	Engine.physics_ticks_per_second = 60


func test_ground_dash(ticks: int = use_parameters(RATES)) -> void:
	var m: DefenseMeasures = measure(ticks)
	m.component.begin_dodge(false, true)
	assert_eq(m.outcomes(20), DefenseMeasures.spans([[O.HIT, 1], [O.PERFECT_DODGE, 6], [O.DODGED, 2], [O.HIT, 11]]))


func test_air_dash(ticks: int = use_parameters(RATES)) -> void:
	var m: DefenseMeasures = measure(ticks)
	m.component.begin_dodge(true, true)
	assert_eq(m.outcomes(18), DefenseMeasures.spans([[O.HIT, 1], [O.PERFECT_DODGE, 5], [O.DODGED, 1], [O.HIT, 11]]))


func test_dash_without_iframes_and_ended_dash() -> void:
	var m: DefenseMeasures = measure(1)
	m.component.begin_dodge(false, false)
	assert_eq(m.outcomes(20), DefenseMeasures.spans([[O.HIT, 20]]), "third dash in a row")
	m.component.begin_dodge(false, true)
	m.play(3)
	m.component.end_dodge()
	assert_eq(m.outcomes(5), DefenseMeasures.spans([[O.HIT, 5]]), "jumped out of the dash")


func test_guard(ticks: int = use_parameters(RATES)) -> void:
	var m: DefenseMeasures = measure(ticks)
	m.component.begin_guard()
	assert_eq(m.outcomes(60), DefenseMeasures.spans([[O.HIT, 2], [O.PERFECT_PARRY, 6], [O.GUARDED, 52]]))
	m.component.end_guard()
	assert_eq(m.outcomes(3), DefenseMeasures.spans([[O.HIT, 3]]), "released")


## "Within 20f of a failed parry": from the press or from its end? Only cases that both readings share are tested.
func test_mashing_narrows_the_window(ticks: int = use_parameters(RATES)) -> void:
	assert_true(measure(ticks).second_guard_is_narrow(2, 5), "tapped twice")
	assert_true(measure(ticks).second_guard_is_narrow(9, 5), "failed, pressed again 14f after the press")
	assert_false(measure(ticks).second_guard_is_narrow(9, 30), "waited long enough")
	var narrow: DefenseMeasures = measure(ticks)
	narrow.second_guard_is_narrow(2, 5)
	narrow.component.end_guard()
	narrow.play(5)
	narrow.component.begin_guard()
	var seen: Array[int] = narrow.outcomes(12)
	assert_eq(seen.slice(0, 5), DefenseMeasures.spans([[O.HIT, 2], [O.PERFECT_PARRY, 3]]), "3 to 5 still parry")
	assert_does_not_have(seen.slice(5), O.PERFECT_PARRY)
	assert_eq(seen.slice(8), DefenseMeasures.spans([[O.GUARDED, 4]]))


func test_successful_parry_is_no_failed_one() -> void:
	var m: DefenseMeasures = measure(1)
	m.component.begin_guard()
	m.play(4)
	m.note(O.PERFECT_PARRY)
	m.component.end_guard()
	m.play(3)
	m.component.begin_guard()
	assert_eq(m.outcomes(9), DefenseMeasures.spans([[O.HIT, 2], [O.PERFECT_PARRY, 6], [O.GUARDED, 1]]))


func test_riposte_lasts_30_frames(ticks: int = use_parameters(RATES)) -> void:
	for outcome: HitResult.Outcome in [O.PERFECT_DODGE, O.PERFECT_PARRY]:
		var m: DefenseMeasures = measure(ticks)
		assert_false(m.component.has_riposte())
		m.note(outcome)
		assert_eq(m.riposte_frames(), 30.0, O.find_key(outcome))
		m.note(outcome)
		m.component.consume_riposte()
		assert_false(m.component.has_riposte(), "only the next attack")
	var none: DefenseMeasures = measure(ticks)
	for outcome: HitResult.Outcome in [O.DODGED, O.GUARDED, O.GUARD_BROKEN, O.HIT]:
		none.note(outcome)
		assert_false(none.component.has_riposte(), O.find_key(outcome))


func test_immune_for_30_frames_after_2_hits_in_60(ticks: int = use_parameters(RATES)) -> void:
	for gap: int in [1, 30, 59, 60]:
		var m: DefenseMeasures = measure(ticks)
		m.note(O.HIT)
		assert_eq(m.outcomes(gap), DefenseMeasures.spans([[O.HIT, gap]]), "one hit protects from nothing")
		m.note(O.HIT)
		assert_eq(m.outcomes(33), DefenseMeasures.spans([[O.IGNORED, 30], [O.HIT, 3]]), "hits %df apart" % gap)
	var late: DefenseMeasures = measure(ticks)
	late.note(O.HIT)
	late.play(61)
	late.note(O.HIT)
	assert_eq(late.outcomes(3), DefenseMeasures.spans([[O.HIT, 3]]), "61f apart")


func test_dodges_and_parries_are_no_hits_taken() -> void:
	var m: DefenseMeasures = measure(1)
	for outcome: HitResult.Outcome in [O.PERFECT_DODGE, O.DODGED, O.PERFECT_PARRY]:
		m.note(outcome)
		m.note(outcome)
		assert_eq(m.outcomes(1), DefenseMeasures.spans([[O.HIT, 1]]), O.find_key(outcome))


func test_armour_and_reset() -> void:
	var m: DefenseMeasures = measure(1)
	m.component.set_armour(HitData.Reaction.FLINCH)
	m.play(1)
	assert_eq(m.component.snapshot().armour, HitData.Reaction.FLINCH)
	m.component.begin_guard()
	m.note(O.PERFECT_DODGE)
	m.note(O.HIT)
	m.note(O.HIT)
	m.component.reset()
	assert_eq(m.component.snapshot().armour, HitData.Reaction.NONE)
	assert_false(m.component.has_riposte())
	assert_eq(m.outcomes(12), DefenseMeasures.spans([[O.HIT, 12]]), "as new")


func test_snapshot_is_a_copy() -> void:
	var m: DefenseMeasures = measure(1)
	m.component.begin_guard()
	m.play(5)
	var kept: DefenceState = m.component.snapshot()
	m.play(5)
	assert_eq(kept.guard_frame, 5, "all contacts of a tick see the same state")
