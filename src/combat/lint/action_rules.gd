class_name ActionRules extends RefCounted
## Rules about one ActionData that hold for every weapon and enemy (QA Test Strategy 3).
## Pure functions from an action to messages without a path; tested with actions built in code.

## Combat Design 6.2: a light hit is the shortest first contact, a heavy one the longest.
const HITSTOP_LIGHT: int = 3
const HITSTOP_HEAVY: int = 6
const HITSTOP_LAUNCHER: int = 7
## Only for the later hits of an action with several.
const HITSTOP_LATER: int = 1
const FILE_PREFIX := "attack_"
## Hand-written directions have a few decimals only.
const UNIT_TOLERANCE: float = 0.01
## Close to 180 degrees the shortest arc is a matter of rounding.
const MAX_TURN_DEG: float = 179.0


static func check(action: ActionData) -> Array[String]:
	var findings: Array[String] = []
	findings.append_array(check_timing(action))
	findings.append_array(check_hits(action))
	findings.append_array(check_motion(action.motion_keys))
	findings.append_array(check_armour(action))
	findings.append_array(FieldRules.check(action))
	if action.path != null:
		findings.append_array(check_path(action.path, action.total_frames()))
	elif not action.hits.is_empty():
		findings.append("has hits but no path")
	return findings


static func check_name(file: String, id: StringName) -> Array[String]:
	var expected: String = "%s%s.tres" % [FILE_PREFIX, id]
	if id == &"":
		return ["has no id"]
	if file.get_file() != expected:
		return ["id %s belongs into a file named %s" % [id, expected]]
	return []


static func check_timing(action: ActionData) -> Array[String]:
	var findings: Array[String] = []
	var parts: Dictionary[String, int] = {
		"startup": action.startup_frames, "active": action.active_frames, "recovery": action.recovery_frames}
	for part: String in parts:
		if parts[part] <= 0:
			findings.append("%s is %d, must be above 0" % [part, parts[part]])
	if action.is_finisher():
		return findings
	if action.cancel_frame <= action.last_active_frame() or action.cancel_frame > action.total_frames():
		findings.append("cancel frame %d is outside %d-%d and not -1" % [
			action.cancel_frame, action.last_active_frame() + 1, action.total_frames()])
	return findings


static func check_hits(action: ActionData) -> Array[String]:
	var findings: Array[String] = []
	for i: int in action.hits.size():
		var hit: HitData = action.hits[i]
		if hit == null:
			findings.append("hit %d is empty" % i)
			continue
		var is_later: bool = hit.group != action.hits[0].group if action.hits[0] != null else false
		for problem: String in _check_window(hit, action) + _check_hitstop(hit, is_later) + _check_reaction(hit):
			findings.append("hit %d: %s" % [i, problem])
	return findings


static func _check_window(hit: HitData, action: ActionData) -> Array[String]:
	if hit.first_frame > hit.last_frame:
		return ["frames %d-%d run backwards" % [hit.first_frame, hit.last_frame]]
	if hit.first_frame <= action.startup_frames or hit.last_frame > action.last_active_frame():
		return ["frames %d-%d are outside the active frames %d-%d" % [
			hit.first_frame, hit.last_frame, action.startup_frames + 1, action.last_active_frame()]]
	return []


static func _check_hitstop(hit: HitData, is_later: bool) -> Array[String]:
	var stop: int = hit.hitstop_frames
	if hit.flags & HitData.FLAG_LAUNCH:
		return [] if stop == HITSTOP_LAUNCHER else ["hitstop %d, a launcher has %d" % [stop, HITSTOP_LAUNCHER]]
	if (stop >= HITSTOP_LIGHT and stop <= HITSTOP_HEAVY) or (is_later and stop == HITSTOP_LATER):
		return []
	return ["hitstop %d is outside %d-%d" % [stop, HITSTOP_LIGHT, HITSTOP_HEAVY]]


static func _check_reaction(hit: HitData) -> Array[String]:
	if hit.reaction == HitData.Reaction.GUARD_BREAK:
		return ["reaction GUARD_BREAK is only produced by the resolver"]
	if not hit.flags & HitData.FLAG_LAUNCH:
		return ["reaction LAUNCH without the launch flag"] if hit.reaction == HitData.Reaction.LAUNCH else []
	var problems: Array[String] = []
	if hit.launch_height_m <= 0.0:
		problems.append("launches without a launch height")
	if hit.reaction != HitData.Reaction.LAUNCH:
		problems.append("launches without the reaction LAUNCH")
	return problems


static func check_motion(keys: PackedVector2Array) -> Array[String]:
	if keys.is_empty():
		return []
	var findings: Array[String] = []
	if keys[0] != Vector2.ZERO:
		findings.append("motion starts with %s, must be (0, 0)" % keys[0])
	for i: int in range(1, keys.size()):
		if keys[i].x <= keys[i - 1].x:
			findings.append("motion key %d does not come after the one before" % i)
	return findings


static func check_armour(action: ActionData) -> Array[String]:
	if action.armour == HitData.Reaction.NONE:
		return []
	var first: int = action.armour_first_frame
	var last: int = action.armour_last_frame
	if first < 1 or first > last or last > action.total_frames():
		return ["armour frames %d-%d are not inside 1-%d" % [first, last, action.total_frames()]]
	return []


static func check_path(path: HitPathData, total_frames: int) -> Array[String]:
	var count: int = path.frames.size()
	if count == 0 or path.grips.size() != count or path.directions.size() != count:
		return ["path has %d frames, %d grips and %d directions" % [
			count, path.grips.size(), path.directions.size()]]
	var findings: Array[String] = []
	if path.frames[0] != 0.0:
		findings.append("path starts at frame %s, must be 0" % path.frames[0])
	if path.frames[-1] < total_frames:
		findings.append("path ends at frame %s, the action at %d" % [path.frames[-1], total_frames])
	if path.length_m <= 0.0 or path.radius_m <= 0.0 or path.handle_m < 0.0 or path.handle_m >= path.length_m:
		findings.append("path has no striking part: length %s, handle %s, radius %s" % [
			path.length_m, path.handle_m, path.radius_m])
	for i: int in count:
		findings.append_array(_check_path_key(path, i))
	return findings


static func _check_path_key(path: HitPathData, i: int) -> Array[String]:
	var findings: Array[String] = []
	var direction: Vector3 = path.directions[i]
	if absf(direction.length() - 1.0) > UNIT_TOLERANCE:
		findings.append("path key %d: direction has length %.3f, must be 1" % [i, direction.length()])
	if i == 0:
		return findings
	if path.frames[i] <= path.frames[i - 1]:
		findings.append("path key %d does not come after the one before" % i)
	if rad_to_deg(path.directions[i - 1].angle_to(direction)) > MAX_TURN_DEG:
		findings.append("path key %d turns by 180 degrees, the way round is undefined" % i)
	return findings
