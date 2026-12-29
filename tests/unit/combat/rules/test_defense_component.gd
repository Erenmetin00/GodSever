extends DefenseTestBase
## Dodge, parry and guard windows, parry memory, armour and reset.


func test_nothing_happens_by_itself() -> void:
	_advance(5)
	var state: DefenceState = defense.snapshot()
	assert_eq([state.is_immune, state.dodge, state.dodge_frame, state.guard_frame, state.is_parry_narrowed],
			[false, D.NONE, 0, 0, false])
	assert_false(defense.has_riposte())


func test_perfect_dodge_window_at_every_rate() -> void:
	for step: float in STEPS:
		defense.begin_dodge(false, true)
		assert_eq(_ticks_with(O.PERFECT_DODGE, step, 18.0), _ticks_in(2, 7, step), "ground, step %f" % step)
		defense.begin_dodge(true, true)
		assert_eq(_ticks_with(O.PERFECT_DODGE, step, 18.0), _ticks_in(2, 6, step), "air, step %f" % step)


func test_plain_dodge_frames_at_every_rate() -> void:
	for step: float in STEPS:
		defense.begin_dodge(false, true)
		assert_eq(_ticks_with(O.DODGED, step, 18.0), _ticks_in(8, 9, step), "ground, step %f" % step)
		defense.begin_dodge(true, true)
		assert_eq(_ticks_with(O.DODGED, step, 18.0), _ticks_in(7, 7, step), "air, step %f" % step)


func test_parry_window_at_every_rate() -> void:
	for step: float in STEPS:
		defense.reset()
		defense.begin_guard()
		assert_eq(_ticks_with(O.PERFECT_PARRY, step, 18.0), _ticks_in(3, 8, step), "step %f" % step)


func test_narrowed_window_at_every_rate() -> void:
	for step: float in STEPS:
		defense.reset()
		defense.begin_guard()
		defense.end_guard()
		defense.begin_guard()
		assert_eq(_ticks_with(O.PERFECT_PARRY, step, 18.0), _ticks_in(3, 5, step), "step %f" % step)


func test_frames_agree_with_the_action_runner() -> void:
	var runner := ActionRunner.new()
	add_child_autofree(runner)
	var action := ActionData.new()
	action.startup_frames = 200
	action.active_frames = 1
	action.recovery_frames = 1
	for step: float in STEPS:
		runner.interrupt()
		runner.request(action)
		defense.begin_dodge(false, true)
		defense.begin_guard()
		var differences: Array[String] = []
		for tick: int in roundi(180.0 / step):
			runner.advance(step)
			defense.advance(step)
			var state: DefenceState = defense.snapshot()
			if state.dodge_frame != runner.frame() or state.guard_frame != runner.frame():
				differences.append("tick %d" % tick)
		assert_eq(differences, [] as Array[String], "step %f" % step)


func test_dodge_without_iframes_protects_from_nothing() -> void:
	defense.begin_dodge(false, false)
	assert_eq(_ticks_with(O.HIT, 1.0, 20.0).size(), 20)


func test_ended_dodge_protects_from_nothing() -> void:
	defense.begin_dodge(false, true)
	_advance(3)
	defense.end_dodge()
	assert_eq(_outcome(), O.HIT)


func test_standing_time_changes_no_frame() -> void:
	defense.begin_guard()
	_advance(3)
	for i: int in 20:
		defense.advance(0.0)
	assert_eq(defense.snapshot().guard_frame, 3)


## Presses, plays `held` frames, releases, waits `pause` frames, presses again.
func _is_second_press_narrowed(held: int, pause: int) -> bool:
	defense.reset()
	defense.begin_guard()
	_advance(held)
	defense.end_guard()
	_advance(pause)
	defense.begin_guard()
	return defense.snapshot().is_parry_narrowed


func test_retry_after_an_early_release_counts_from_the_release() -> void:
	for held: int in [1, 2, 3, 8]:
		assert_true(_is_second_press_narrowed(held, 0), "held %d, at once" % held)
		assert_true(_is_second_press_narrowed(held, 20), "held %d, 20f" % held)
		assert_false(_is_second_press_narrowed(held, 21), "held %d, 21f" % held)


func test_retry_after_a_long_guard_counts_from_the_end_of_the_window() -> void:
	assert_true(_is_second_press_narrowed(9, 19))
	assert_false(_is_second_press_narrowed(9, 20))
	assert_true(_is_second_press_narrowed(12, 16))
	assert_false(_is_second_press_narrowed(12, 17))
	assert_false(_is_second_press_narrowed(29, 0), "a guard held on purpose is no mashing")


func test_retry_limit_is_exact_with_fractions() -> void:
	for step: float in STEPS:
		defense.reset()
		defense.begin_guard()
		defense.end_guard()
		var ticks: int = floori(20.0 / step + 0.0001)
		for i: int in ticks:
			defense.advance(step)
		defense.begin_guard()
		assert_true(defense.snapshot().is_parry_narrowed, "step %f, last tick" % step)
		defense.reset()
		defense.begin_guard()
		defense.end_guard()
		for i: int in ticks + 1:
			defense.advance(step)
		defense.begin_guard()
		assert_false(defense.snapshot().is_parry_narrowed, "step %f, one tick later" % step)


func test_failing_again_keeps_the_window_narrow() -> void:
	assert_true(_is_second_press_narrowed(3, 17))
	_advance(3)
	defense.end_guard()
	_advance(17)
	defense.begin_guard()
	assert_true(defense.snapshot().is_parry_narrowed)


func test_successful_parry_is_no_failure() -> void:
	for frame: int in [3, 8]:
		defense.reset()
		defense.begin_guard()
		_advance(frame)
		_note(O.PERFECT_PARRY)
		defense.end_guard()
		defense.begin_guard()
		assert_false(defense.snapshot().is_parry_narrowed, "parried on %d, released at once" % frame)
		defense.reset()
		defense.begin_guard()
		_advance(frame)
		_note(O.PERFECT_PARRY)
		_advance(6)
		defense.end_guard()
		defense.begin_guard()
		assert_false(defense.snapshot().is_parry_narrowed, "parried on %d, held on" % frame)


func test_successful_parry_forgives_the_failure_before() -> void:
	assert_true(_is_second_press_narrowed(3, 5))
	_advance(4)
	_note(O.PERFECT_PARRY)
	defense.end_guard()
	defense.begin_guard()
	assert_false(defense.snapshot().is_parry_narrowed)


func test_one_window_parries_several_hits() -> void:
	defense.begin_guard()
	_advance(4)
	_note(O.PERFECT_PARRY)
	_advance(1)
	assert_eq(_outcome(), O.PERFECT_PARRY)


func test_guard_break_ends_the_guard() -> void:
	defense.begin_guard()
	_advance(10)
	_note(O.GUARD_BROKEN)
	assert_eq(defense.snapshot().guard_frame, 0)


func test_armour_is_passed_on() -> void:
	defense.set_armour(R.FLINCH)
	assert_eq(defense.snapshot().armour, R.FLINCH)
	defense.set_armour(R.NONE)
	assert_eq(defense.snapshot().armour, R.NONE)


func test_reset_forgets_everything() -> void:
	defense.begin_dodge(false, true)
	defense.begin_guard()
	defense.set_armour(R.STUMBLE)
	_note(O.HIT)
	_note(O.HIT)
	_note(O.PERFECT_DODGE)
	_advance(9)
	defense.reset()
	var state: DefenceState = defense.snapshot()
	assert_eq([state.is_immune, state.dodge, state.guard_frame, state.armour, defense.has_riposte()],
			[false, D.NONE, 0, R.NONE, false])
	_note(O.HIT)
	assert_false(defense.snapshot().is_immune, "hits before the reset")
	defense.begin_guard()
	assert_false(defense.snapshot().is_parry_narrowed)
