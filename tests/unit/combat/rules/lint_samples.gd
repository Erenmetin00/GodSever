class_name LintSamples extends RefCounted
## Correct data for the linter tests, built from the rows of the Weapon Design Bible. Tests plant one error each.

const STRING_IDS: Array[StringName] = [&"gs_l1", &"gs_l2", &"gs_l3", &"gs_l4"]


static func hit(first: int, last: int, power: float, stagger: float) -> HitData:
	var result := HitData.new()
	result.first_frame = first
	result.last_frame = last
	result.power = power
	result.stagger = stagger
	return result


static func path(total_frames: int) -> HitPathData:
	var result := HitPathData.new()
	result.frames = [0.0, total_frames * 0.5, total_frames]
	result.grips = [Vector3.UP, Vector3.UP, Vector3.UP]
	result.directions = [Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]
	result.length_m = 2.0
	result.radius_m = 0.2
	return result


static func action(id: StringName, timing: Array[int], cancel: int, power: float, stagger: float) -> ActionData:
	var result := ActionData.new()
	result.id = id
	result.startup_frames = timing[0]
	result.active_frames = timing[1]
	result.recovery_frames = timing[2]
	result.cancel_frame = cancel
	result.motion_keys = [Vector2.ZERO, Vector2(timing[0], 1.0)]
	result.hits = [hit(timing[0] + 1, timing[0] + timing[1], power, stagger)]
	result.path = path(result.total_frames())
	return result


static func light() -> ActionData:
	return action(&"gs_l1", [12, 4, 22], 22, 44.0, 8.0)


static func launcher() -> ActionData:
	var result: ActionData = action(&"gs_bh", [15, 5, 28], 26, 58.0, 14.0)
	result.commitment = ActionData.Commitment.FIRM
	result.hits[0].flags = HitData.FLAG_LAUNCH
	result.hits[0].reaction = HitData.Reaction.LAUNCH
	result.hits[0].launch_height_m = 3.2
	result.hits[0].hitstop_frames = 7
	return result


static func enemy() -> ActionData:
	return action(&"levy_swing", [24, 4, 30], ActionData.FINISHER, 90.0, 0.0)


## L1 to L4 of the Greatsword, continuing into each other.
static func string() -> Array[ActionData]:
	var result: Array[ActionData] = [
		light(),
		action(&"gs_l2", [11, 4, 22], 21, 46.0, 8.0),
		action(&"gs_l3", [13, 5, 24], 24, 54.0, 10.0),
		action(&"gs_l4", [18, 6, 32], ActionData.FINISHER, 106.0, 24.0),
	]
	result[3].commitment = ActionData.Commitment.FIRM
	for i: int in 3:
		result[i].followups = {&"light": STRING_IDS[i + 1]}
	return result
