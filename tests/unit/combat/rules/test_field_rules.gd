extends LintTestCase
## Rules about the fields for charge, pause string, plunge, absorb and juggle weight.


func test_juggle_weight_follows_the_class() -> void:
	_expect({
		"heavy weight on a light hitstop": [func(a: ActionData) -> void:
			a.hits[0].juggle_weight = 18.0, "juggle weight 18.0, must be 8.0"],
		"light weight on a heavy hitstop": [func(a: ActionData) -> void:
			a.hits[0].hitstop_frames = 6, "juggle weight 8.0, must be 18.0"],
		"heavy": [func(a: ActionData) -> void:
			a.hits[0].hitstop_frames = 6
			a.hits[0].juggle_weight = 18.0, ""],
		"launcher weight without launch": [func(a: ActionData) -> void:
			a.hits[0].hitstop_frames = 5
			a.hits[0].juggle_weight = 25.0, "juggle weight 25.0, must be 8.0 or 18.0"],
		"between light and heavy": [func(a: ActionData) -> void: a.hits[0].hitstop_frames = 4, ""],
		"empty hit": [func(a: ActionData) -> void: a.hits[0] = null, ""],
	}, LintSamples.light, FieldRules.check_juggle)
	_expect({
		"weight of a heavy": [func(a: ActionData) -> void:
			a.hits[0].juggle_weight = 18.0, "juggle weight 18.0, must be 25.0"],
	}, LintSamples.launcher, FieldRules.check_juggle)


## The later hits of an action have one frame of hitstop, which says nothing about their class.
func test_juggle_weight_of_a_later_hit() -> void:
	for weight: float in [8.0, 18.0, 25.0]:
		var action: ActionData = LintSamples.light()
		var later: HitData = LintSamples.hit(15, 16, 10.0, 1.0)
		later.group = 1
		later.hitstop_frames = 1
		later.juggle_weight = weight
		action.hits.append(later)
		assert_eq(FieldRules.check_juggle(action).is_empty(), weight != 25.0, str(weight))


func test_charge() -> void:
	_expect({
		"no levels": [func(a: ActionData) -> void: a.charge_levels = [], "skips 20 frames without charge levels"],
		"no charge at all": [func(a: ActionData) -> void:
			a.charge_levels = []
			a.charge_skip_frames = 0, ""],
		"frames fall": [func(a: ActionData) -> void:
			a.charge_levels = [Vector2(45, 1.0), Vector2(45, 1.6)], "charge level 2"],
		"power falls": [func(a: ActionData) -> void:
			a.charge_levels = [Vector2(20, 1.6), Vector2(45, 1.6)], "charge level 2"],
		"weaker than uncharged": [func(a: ActionData) -> void:
			a.charge_levels = [Vector2(20, 0.9), Vector2(45, 1.6)], "charge level 1 multiplies by 0.9"],
		"level before the hold": [func(a: ActionData) -> void:
			a.charge_levels = [Vector2(19, 1.0), Vector2(45, 1.6)], "charge level 1 is reached at frame 19"],
		"skips the whole startup": [func(a: ActionData) -> void:
			a.charge_levels = [Vector2(45, 1.6)]
			a.charge_skip_frames = 40, "charge skips 40 frames"],
	}, LintSamples.charged, FieldRules.check_charge)


func test_pause_window() -> void:
	_expect({
		"one frame": [func(a: ActionData) -> void: a.pause_last_frame = 14, ""],
		"backwards": [func(a: ActionData) -> void: a.pause_last_frame = 13, "pause frames 14-13"],
		"starts on the cancel frame": [func(a: ActionData) -> void: a.pause_first_frame = 0, "pause frames 0-30"],
		"no followup": [func(a: ActionData) -> void: a.pause_followup = &"", "without a pause followup"],
		"finisher": [func(a: ActionData) -> void: a.cancel_frame = ActionData.FINISHER, "has no cancel frame"],
	}, LintSamples.pausing, FieldRules.check_pause)


func test_plunge() -> void:
	_expect({
		"on the ground": [func(a: ActionData) -> void: a.is_air = false, "plunge is not an air action"],
		"no landing hit": [func(a: ActionData) -> void: a.hits.remove_at(1), "one hit group"],
		"active outlasts the landing hit": [func(a: ActionData) -> void:
			a.hits[1].last_frame = 21, "landing hit ends at frame 21, Active at 22"],
		"no active frame to fall in": [func(a: ActionData) -> void:
			a.hits[0].last_frame = 15
			a.hits[1].first_frame = 15, "no active frame before the landing hit"],
		"moves while it holds": [func(a: ActionData) -> void:
			a.motion_keys = [Vector2.ZERO, Vector2(20, 1.0)], "motion runs until frame 20"],
		"blade moves while it holds": [func(a: ActionData) -> void:
			a.path.frames = [0.0, 17.0, 18.5, 56.0]
			a.path.directions = [Vector3.RIGHT, Vector3.RIGHT, Vector3.FORWARD, Vector3.FORWARD], "path moves on frame 19"],
		"fall hits reach into the landing": [func(a: ActionData) -> void:
			a.hits[0].last_frame = 20, "starts at frame 20, the hits before end at 20"],
	}, LintSamples.plunge, FieldRules.check_plunge)
	assert_eq(FieldRules.check_plunge(LintSamples.light()), [] as Array[String], "not a plunge")


func test_absorb() -> void:
	_expect({
		"until the hit": [func(a: ActionData) -> void: a.absorb_last_frame = 21, ""],
		"during the hit": [func(a: ActionData) -> void: a.absorb_last_frame = 22, "absorb frames 1-22"],
		"backwards": [func(a: ActionData) -> void: a.absorb_first_frame = 21, "absorb frames 21-20"],
		"from frame 0": [func(a: ActionData) -> void: a.absorb_first_frame = 0, "absorb frames 0-20"],
		"no effect": [func(a: ActionData) -> void: a.absorb_damage_share = 1.0, "absorb damage share 1"],
		"heals": [func(a: ActionData) -> void: a.absorb_damage_share = -0.5, "absorb damage share -0.5"],
		"takes nothing": [func(a: ActionData) -> void: a.absorb_damage_share = 0.0, ""],
		"none": [func(a: ActionData) -> void:
			a.absorb_first_frame = 0
			a.absorb_last_frame = 0
			a.absorb_damage_share = 1.0, ""],
	}, LintSamples.absorbing, FieldRules.check_absorb)


func test_all_rules_are_connected() -> void:
	for sample: Callable in [LintSamples.charged, LintSamples.pausing, LintSamples.plunge, LintSamples.absorbing]:
		assert_eq(ActionRules.check(sample.call()), [] as Array[String])
	var action: ActionData = LintSamples.plunge()
	action.is_air = false
	action.charge_skip_frames = 5
	action.pause_first_frame = 5
	action.absorb_first_frame = 5
	var findings: String = str(ActionRules.check(action))
	for part: String in ["air action", "charge levels", "pause followup", "absorb"]:
		assert_string_contains(findings, part)
