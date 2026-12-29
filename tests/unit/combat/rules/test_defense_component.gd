extends GutTest
## Every timer is checked at 60 and 120 Hz and under slows. "Frame n" is the tick, or the group of ticks, that plays
## the n-th authored frame after an event.

const O := HitResult.Outcome
const D := DefenceState.Dodge
const R := HitData.Reaction
## Authored frames per tick: 60 Hz, 120 Hz, perfect dodge slow at 60 and 120 Hz, status slow, odd rate.
const STEPS: Array[float] = [1.0, 0.5, 0.3, 0.15, 0.4, 1.0 / 3.0]

var config: DefenseConfig = preload("res://data/combat/defense_config.tres")
var defense: DefenseComponent


func before_each() -> void:
	defense = DefenseComponent.new()
	defense.config = config
	defense.has_hit_immunity = true
	add_child_autofree(defense)


func _note(outcome: O) -> void:
	var result := HitResult.new()
	result.outcome = outcome
	defense.note_result(result)


func _advance(frames: int) -> void:
	for i: int in frames:
		defense.advance(1.0)


## Outcome of a plain hit against the current state.
func _outcome() -> O:
	var request := HitRequest.new()
	request.hit = HitData.new()
	return HitResolver.resolve(request, defense.snapshot(), config).outcome


## Ticks of length `step` whose state gives `outcome`, 1-based.
func _ticks_with(outcome: O, step: float, frames: float) -> Array[int]:
	var result: Array[int] = []
	for tick: int in range(1, roundi(frames / step) + 1):
		defense.advance(step)
		if _outcome() == outcome:
			result.append(tick)
	return result


## Ticks that end inside the authored frames first..last, computed without adding fractions up.
func _ticks_in(first: int, last: int, step: float) -> Array[int]:
	var result: Array[int] = []
	for tick: int in range(1, 1000):
		var time: float = tick * step
		if time > first - 1 + 0.0001 and time < last + 0.0001:
			result.append(tick)
	return result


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
