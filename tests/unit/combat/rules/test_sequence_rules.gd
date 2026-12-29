extends GutTest
## Combat Design 7.5, rule 3. Attack frames: hit on 25-28 of 58 unless a test says otherwise.

const R := HitData.Reaction

var config: DefenseConfig


func before_all() -> void:
	config = load("res://data/combat/defense_config.tres")


func _attack(id: StringName, power: float, reaction: HitData.Reaction, next: StringName = &"") -> ActionData:
	var result: ActionData = LintSamples.enemy()
	result.id = id
	result.cancel_frame = 29
	result.hits[0].power = power
	result.hits[0].reaction = reaction
	if next != &"":
		result.followups = {&"next": next}
	return result


func _findings(actions: Array[ActionData]) -> Array[String]:
	var by_id: Dictionary[StringName, ActionData] = {}
	for action: ActionData in actions:
		by_id[action.id] = action
	return SequenceRules.check(actions[0], by_id, config)


## Between the last frame of one hit (28) and the first of the next (28 + 25) lie 25 frames.
func test_a_reaction_that_covers_the_pause_joins_the_hits() -> void:
	var cases: Dictionary[HitData.Reaction, bool] = {
		R.NONE: false, R.FLINCH: false, R.STUMBLE: true, R.KNOCKDOWN: true, R.LAUNCH: true}
	for reaction: HitData.Reaction in cases:
		var findings: Array[String] = _findings([
			_attack(&"a", 350.0, reaction, &"b"), _attack(&"b", 350.0, reaction, &"c"), _attack(&"c", 1.0, reaction)])
		assert_eq(findings.size() == 1, cases[reaction], "%s: %s" % [R.keys()[reaction], findings])


## Stumble ends after 24 frames, the first i-frame of a dash is its second: 26 frames are a gap, 25 are not.
func test_the_gap_is_long_enough_to_dash() -> void:
	for later: int in [0, 1]:
		var second: ActionData = _attack(&"b", 350.0, R.STUMBLE)
		second.startup_frames += later
		second.hits[0].first_frame += later
		second.hits[0].last_frame += later
		var first: ActionData = _attack(&"a", 350.0, R.STUMBLE, &"b")
		first.hits.append(_later_hit(28, 1.0))
		assert_eq(_findings([first, second]).size(), 1 - later, "%d frames" % (25 + later))


func _later_hit(frame: int, power: float) -> HitData:
	var result: HitData = LintSamples.hit(frame, frame, power, 0.0)
	result.group = 1
	result.reaction = R.STUMBLE
	return result


func test_exactly_700_is_allowed() -> void:
	var first: ActionData = _attack(&"a", 350.0, R.KNOCKDOWN, &"b")
	assert_eq(_findings([first, _attack(&"b", 350.0, R.FLINCH)]), [] as Array[String])


func test_groups_add_up_but_windows_of_one_group_do_not() -> void:
	var action: ActionData = _attack(&"a", 350.0, R.STUMBLE)
	action.hits.append(_later_hit(27, 350.0))
	action.hits.append(_later_hit(28, 340.0))
	assert_eq(_findings([action]), [] as Array[String], "same group")
	action.hits[2].group = 2
	assert_string_contains(str(_findings([action])), "a reaches 1040.0 damage")


## Guarding does not help against these: the guard breaks and Kael is stunned for 40 frames.
func test_a_guard_break_counts_as_a_reaction() -> void:
	for attack_class: HitData.AttackClass in [HitData.AttackClass.CRUSHING, HitData.AttackClass.CLASH]:
		var first: ActionData = _attack(&"a", 350.0, R.FLINCH, &"b")
		first.hits[0].attack_class = attack_class
		var second: ActionData = _attack(&"b", 350.0, R.FLINCH, &"c")
		second.hits[0].attack_class = attack_class
		assert_eq(_findings([first, second, _attack(&"c", 1.0, R.FLINCH)]).size(), 1)


func test_without_a_cancel_frame_the_recovery_is_a_gap() -> void:
	var first: ActionData = _attack(&"a", 350.0, R.KNOCKDOWN, &"b")
	first.cancel_frame = ActionData.FINISHER
	first.hits.append(_later_hit(28, 350.0))
	assert_eq(_findings([first, _attack(&"b", 350.0, R.KNOCKDOWN)]), [] as Array[String])


func test_a_loop_is_found_and_ends() -> void:
	var looping: ActionData = _attack(&"a", 100.0, R.STUMBLE, &"a")
	assert_string_contains(str(_findings([looping])), "a > a > a > a > a > a > a > a reaches 800.0 damage")
	assert_eq(_findings([_attack(&"a", 100.0, R.FLINCH, &"a")]), [] as Array[String], "a loop with gaps")
	assert_eq(_findings([_attack(&"a", 0.0, R.STUMBLE, &"a")]), [] as Array[String], "a loop without damage")


## The first hit leaves a gap; what follows is still too much.
func test_a_sequence_may_begin_in_the_middle_of_an_action() -> void:
	var action: ActionData = _attack(&"a", 10.0, R.NONE)
	action.active_frames = 40
	for i: int in 3:
		var hit: HitData = _later_hit(60 + i, 250.0)
		hit.group = i + 1
		action.hits.append(hit)
	assert_string_contains(str(_findings([action])), "reaches 750.0 damage")


func test_every_branch_is_followed() -> void:
	var first: ActionData = _attack(&"a", 350.0, R.KNOCKDOWN, &"b")
	first.pause_followup = &"c"
	first.hits.append(_later_hit(28, 10.0))
	assert_string_contains(str(_findings([
		first, _attack(&"b", 10.0, R.FLINCH), _attack(&"c", 350.0, R.FLINCH)])), "a > c reaches 710")


func test_missing_followups_and_empty_hits_are_left_to_other_rules() -> void:
	var action: ActionData = _attack(&"a", 350.0, R.KNOCKDOWN, &"nowhere")
	action.hits.append(null)
	assert_eq(_findings([action]), [] as Array[String])
