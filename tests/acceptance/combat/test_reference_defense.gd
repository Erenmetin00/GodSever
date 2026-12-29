extends "res://tests/acceptance/support/combat/defense_cases.gd"
## Proves the timer tests with a correct component and with planted mistakes.


func make_component() -> DefenseComponent:
	return ReferenceDefense.new()


func test_one_frame_too_few_or_many_is_caught() -> void:
	for error: float in [-1.0, 1.0]:
		var m: DefenseMeasures = measure(1)
		(m.component as ReferenceDefense).riposte_error = error
		m.note(O.PERFECT_PARRY)
		assert_ne(m.riposte_frames(), 30.0)
		(m.component as ReferenceDefense).immunity_error = error
		m.note(O.HIT)
		m.note(O.HIT)
		assert_ne(m.outcomes(33), DefenseMeasures.spans([[O.IGNORED, 30], [O.HIT, 3]]))


func test_forgotten_mashing_is_caught() -> void:
	var m: DefenseMeasures = measure(1)
	(m.component as ReferenceDefense).forgets_failed_parry = true
	assert_false(m.second_guard_is_narrow(9, 5))
