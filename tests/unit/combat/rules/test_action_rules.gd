extends GutTest
## One planted error per rule: the untouched sample must pass, the changed one must be named.

const R := HitData.Reaction


## Label -> [change, part of the expected message]. A message of "" means the change is allowed.
func _expect(cases: Dictionary[String, Array], sample: Callable, check: Callable) -> void:
	assert_eq(check.call(sample.call()), [] as Array[String], "untouched sample")
	for label: String in cases:
		var action: ActionData = sample.call()
		(cases[label][0] as Callable).call(action)
		var findings: Array[String] = check.call(action)
		if cases[label][1] == "":
			assert_eq(findings, [] as Array[String], label)
		else:
			assert_eq(findings.size(), 1, "%s: exactly one finding in %s" % [label, findings])
			assert_string_contains(str(findings), cases[label][1])


func test_timing() -> void:
	_expect({
		"no startup": [func(a: ActionData) -> void: a.startup_frames = 0, "startup is 0"],
		"no active": [func(a: ActionData) -> void: a.active_frames = 0, "active is 0"],
		"negative recovery": [func(a: ActionData) -> void:
			a.recovery_frames = -1
			a.cancel_frame = ActionData.FINISHER, "recovery is -1"],
		"cancel on the last active frame": [func(a: ActionData) -> void: a.cancel_frame = 16, "cancel frame 16"],
		"cancel right after active": [func(a: ActionData) -> void: a.cancel_frame = 17, ""],
		"cancel on the last frame": [func(a: ActionData) -> void: a.cancel_frame = 38, ""],
		"cancel after the end": [func(a: ActionData) -> void: a.cancel_frame = 39, "cancel frame 39"],
		"cancel 0": [func(a: ActionData) -> void: a.cancel_frame = 0, "cancel frame 0"],
		"finisher": [func(a: ActionData) -> void: a.cancel_frame = ActionData.FINISHER, ""],
	}, LintSamples.light, ActionRules.check_timing)


func test_hit_windows() -> void:
	_expect({
		"first active frame only": [func(a: ActionData) -> void: a.hits[0].last_frame = 13, ""],
		"last active frame only": [func(a: ActionData) -> void: a.hits[0].first_frame = 16, ""],
		"one frame early": [func(a: ActionData) -> void: a.hits[0].first_frame = 12, "outside the active frames"],
		"one frame late": [func(a: ActionData) -> void: a.hits[0].last_frame = 17, "outside the active frames"],
		"backwards": [func(a: ActionData) -> void:
			a.hits[0].first_frame = 15
			a.hits[0].last_frame = 14, "backwards"],
		"empty": [func(a: ActionData) -> void: a.hits[0] = null, "is empty"],
	}, LintSamples.light, ActionRules.check_hits)


func test_hitstop_and_reaction_of_a_plain_hit() -> void:
	_expect({
		"too short": [func(a: ActionData) -> void: a.hits[0].hitstop_frames = 2, "hitstop 2"],
		"heavy": [func(a: ActionData) -> void: a.hits[0].hitstop_frames = 6, ""],
		"as long as a launcher": [func(a: ActionData) -> void: a.hits[0].hitstop_frames = 7, "hitstop 7"],
		"later hit with 1": [func(a: ActionData) -> void: _add_group(a, 1), ""],
		"later hit with 2": [func(a: ActionData) -> void: _add_group(a, 2), "hitstop 2"],
		"first hit with 1": [func(a: ActionData) -> void: a.hits[0].hitstop_frames = 1, "hitstop 1"],
		"launch reaction only": [func(a: ActionData) -> void: a.hits[0].reaction = R.LAUNCH, "without the launch flag"],
		"guard break": [func(a: ActionData) -> void: a.hits[0].reaction = R.GUARD_BREAK, "GUARD_BREAK"],
	}, LintSamples.light, ActionRules.check_hits)


func _add_group(action: ActionData, hitstop: int) -> void:
	var later: HitData = LintSamples.hit(15, 16, 10.0, 1.0)
	later.group = 1
	later.hitstop_frames = hitstop
	action.hits.append(later)


func test_launcher() -> void:
	_expect({
		"hitstop of a heavy": [func(a: ActionData) -> void: a.hits[0].hitstop_frames = 6, "a launcher has 7"],
		"no height": [func(a: ActionData) -> void: a.hits[0].launch_height_m = 0.0, "without a launch height"],
		"weak reaction": [func(a: ActionData) -> void: a.hits[0].reaction = R.STUMBLE, "without the reaction LAUNCH"],
	}, LintSamples.launcher, ActionRules.check_hits)


func test_motion() -> void:
	_expect({
		"none": [func(a: ActionData) -> void: a.motion_keys = [], ""],
		"late start": [func(a: ActionData) -> void: a.motion_keys = [Vector2(1, 0), Vector2(5, 1)], "motion starts"],
		"moved start": [func(a: ActionData) -> void: a.motion_keys = [Vector2(0, 1), Vector2(5, 1)], "motion starts"],
		"same frame twice": [func(a: ActionData) -> void:
			a.motion_keys = [Vector2.ZERO, Vector2(5, 1), Vector2(5, 2)], "motion key 2"],
	}, LintSamples.light, func(a: ActionData) -> Array[String]: return ActionRules.check_motion(a.motion_keys))


func test_path() -> void:
	_expect({
		"no keys": [func(a: ActionData) -> void: a.path = HitPathData.new(), "path has 0 frames"],
		"missing grip": [func(a: ActionData) -> void: a.path.grips = [Vector3.UP], "1 grips"],
		"missing direction": [func(a: ActionData) -> void: a.path.directions = [Vector3.UP], "1 directions"],
		"late start": [func(a: ActionData) -> void: a.path.frames = [1.0, 19.0, 38.0], "path starts at frame 1"],
		"falling frames": [func(a: ActionData) -> void: a.path.frames = [0.0, 38.0, 38.0], "path key 2 does not"],
		"early end": [func(a: ActionData) -> void: a.path.frames = [0.0, 19.0, 37.0], "path ends at frame 37"],
		"no length": [func(a: ActionData) -> void: a.path.length_m = 0.0, "no striking part"],
		"only handle": [func(a: ActionData) -> void: a.path.handle_m = 2.0, "no striking part"],
		"long direction": [func(a: ActionData) -> void:
			a.path.directions = [Vector3.RIGHT, Vector3.FORWARD * 1.05, Vector3.LEFT], "direction has length 1.05"],
		"rounded direction": [func(a: ActionData) -> void:
			a.path.directions = [Vector3.RIGHT, Vector3(0.707, 0, -0.707), Vector3.FORWARD], ""],
		"half turn": [func(a: ActionData) -> void:
			a.path.directions = [Vector3.RIGHT, Vector3.LEFT, Vector3.LEFT], "path key 1 turns by 180"],
	}, LintSamples.light, func(a: ActionData) -> Array[String]:
		return ActionRules.check_path(a.path, a.total_frames()))


func test_armour() -> void:
	var cases: Dictionary[Vector2i, bool] = {
		Vector2i(1, 38): true, Vector2i(5, 5): true, Vector2i(0, 9): false, Vector2i(9, 8): false, Vector2i(1, 39): false}
	for frames: Vector2i in cases:
		var action: ActionData = LintSamples.light()
		action.armour_first_frame = frames.x
		action.armour_last_frame = frames.y
		assert_eq(ActionRules.check_armour(action).size(), 0, "frames mean nothing without armour")
		action.armour = R.FLINCH
		assert_eq(ActionRules.check_armour(action).is_empty(), cases[frames], str(frames))


func test_name() -> void:
	assert_eq(ActionRules.check_name("res://data/attack_gs_l1.tres", &"gs_l1").size(), 0)
	assert_eq(ActionRules.check_name("res://data/attack_gs_l2.tres", &"gs_l1").size(), 1)
	assert_eq(ActionRules.check_name("res://data/gs_l1.tres", &"gs_l1").size(), 1)
	assert_eq(ActionRules.check_name("res://data/attack_.tres", &"").size(), 1)


func test_all_rules_are_connected() -> void:
	assert_eq(ActionRules.check(LintSamples.light()), [] as Array[String])
	var action: ActionData = LintSamples.light()
	action.recovery_frames = 0
	action.cancel_frame = ActionData.FINISHER
	action.hits[0].hitstop_frames = 20
	action.motion_keys = [Vector2.ONE]
	action.armour = R.FLINCH
	action.path.length_m = 0.0
	assert_eq(ActionRules.check(action).size(), 5, str(ActionRules.check(action)))
	action = LintSamples.light()
	action.path = null
	assert_string_contains(str(ActionRules.check(action)), "no path")


func test_fairness() -> void:
	_expect({
		"short telegraph": [func(a: ActionData) -> void: a.startup_frames = 23, "telegraphs for 23 frames, needs 24"],
		"crimson with 35": [func(a: ActionData) -> void:
			a.startup_frames = 35
			a.hits[0].attack_class = HitData.AttackClass.UNPARRYABLE, "needs 36"],
		"crimson with 36": [func(a: ActionData) -> void:
			a.startup_frames = 36
			a.hits[0].attack_class = HitData.AttackClass.UNPARRYABLE, ""],
		"strongest allowed": [func(a: ActionData) -> void: a.hits[0].power = 350.0, ""],
		"too strong": [func(a: ActionData) -> void: a.hits[0].power = 351.0, "above 350"],
	}, LintSamples.enemy, FairnessRules.check)
