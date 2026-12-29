extends DefenseTestBase
## Fairness immunity and Riposte.


func test_two_hits_within_60_frames_give_30_frames_of_immunity() -> void:
	for step: float in STEPS:
		defense.reset()
		_note(O.HIT)
		for i: int in floori(60.0 / step + 0.0001):
			defense.advance(step)
		_note(O.HIT)
		assert_eq(_ticks_with(O.IGNORED, step, 40.0), _ticks_in(1, 30, step), "step %f" % step)


func test_hits_further_apart_give_no_immunity() -> void:
	_note(O.HIT)
	_advance(61)
	_note(O.HIT)
	assert_eq(_ticks_with(O.IGNORED, 1.0, 40.0), [] as Array[int])


func test_immunity_looks_at_a_sliding_window() -> void:
	_note(O.HIT)
	_advance(61)
	_note(O.HIT)
	_advance(20)
	_note(O.HIT)
	_advance(1)
	assert_true(defense.snapshot().is_immune)


func test_immunity_starts_a_new_count() -> void:
	_note(O.HIT)
	_note(O.HIT)
	_advance(31)
	_note(O.HIT)
	_advance(1)
	assert_false(defense.snapshot().is_immune, "the first hit after immunity")


func test_which_outcomes_count_as_hits_taken() -> void:
	for outcome: O in O.values():
		defense.reset()
		_note(outcome)
		_note(outcome)
		_advance(1)
		assert_eq(defense.snapshot().is_immune, outcome in [O.HIT, O.GUARD_BROKEN], O.keys()[outcome])


func test_enemies_get_no_immunity() -> void:
	var enemy := DefenseComponent.new()
	enemy.config = config
	add_child_autofree(enemy)
	defense = enemy
	for i: int in 5:
		_note(O.HIT)
		_advance(1)
	assert_false(enemy.snapshot().is_immune)


## An attack may be requested before advance(), in the 30 frames after the tick of the dodge.
func test_riposte_lasts_30_frames_at_every_rate() -> void:
	for step: float in STEPS:
		for outcome: O in [O.PERFECT_DODGE, O.PERFECT_PARRY]:
			_note(outcome)
			var ticks: int = 0
			while defense.has_riposte() and ticks < 1000:
				ticks += 1
				defense.advance(step)
			assert_eq(ticks, ceili(30.0 / step - 0.0001), "%s, step %f" % [O.keys()[outcome], step])


func test_riposte_is_used_once_and_only_earned() -> void:
	_note(O.PERFECT_DODGE)
	defense.consume_riposte()
	assert_false(defense.has_riposte())
	for outcome: O in [O.IGNORED, O.DODGED, O.GUARDED, O.GUARD_BROKEN, O.HIT]:
		_note(outcome)
		assert_false(defense.has_riposte(), O.keys()[outcome])
