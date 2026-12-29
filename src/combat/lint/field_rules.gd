class_name FieldRules extends RefCounted
## Rules about the ActionData fields for charge, pause string, plunge and absorb, and about juggle weight.
## Phase 3 plan I-20 to I-26.

## Combat Design 6.
const JUGGLE_LIGHT: float = 8.0
const JUGGLE_HEAVY: float = 18.0
const JUGGLE_LAUNCHER: float = 25.0


static func check(action: ActionData) -> Array[String]:
	return check_charge(action) + check_pause(action) + check_plunge(action) + check_absorb(action)


## For weapons only, hits on Kael have no juggle weight. No field names the class of a hit, but its hitstop does at
## both ends of the scale; in between, and for later hits, light and heavy are both possible.
static func check_juggle(action: ActionData) -> Array[String]:
	var findings: Array[String] = []
	for i: int in action.hits.size():
		var hit: HitData = action.hits[i]
		if hit == null:
			continue
		var allowed: Array[float] = [JUGGLE_LIGHT, JUGGLE_HEAVY]
		if hit.flags & HitData.FLAG_LAUNCH:
			allowed = [JUGGLE_LAUNCHER]
		elif hit.hitstop_frames == ActionRules.HITSTOP_LIGHT:
			allowed = [JUGGLE_LIGHT]
		elif hit.hitstop_frames == ActionRules.HITSTOP_HEAVY:
			allowed = [JUGGLE_HEAVY]
		if hit.juggle_weight not in allowed:
			findings.append("hit %d: juggle weight %s, must be %s" % [
				i, _number(hit.juggle_weight), " or ".join(allowed.map(_number))])
	return findings


static func check_charge(action: ActionData) -> Array[String]:
	var levels: PackedVector2Array = action.charge_levels
	var skip: int = action.charge_skip_frames
	var findings: Array[String] = []
	if levels.is_empty():
		if skip != 0:
			findings.append("skips %d frames without charge levels" % skip)
		return findings
	if skip < 0 or skip >= action.startup_frames:
		findings.append("charge skips %d frames of a startup of %d" % [skip, action.startup_frames])
	if levels[0].x < skip:
		findings.append("charge level 1 is reached at frame %s, the hold lasts %d" % [_number(levels[0].x), skip])
	if levels[0].y < 1.0:
		findings.append("charge level 1 multiplies by %s, must be at least 1" % _number(levels[0].y))
	for i: int in range(1, levels.size()):
		if levels[i].x <= levels[i - 1].x or levels[i].y <= levels[i - 1].y:
			findings.append("charge level %d is not later and stronger than the one before" % (i + 1))
	return findings


## The window counts from the Cancel frame and may outlast the action (I-21), so it has no upper limit here.
static func check_pause(action: ActionData) -> Array[String]:
	var first: int = action.pause_first_frame
	var last: int = action.pause_last_frame
	var findings: Array[String] = []
	if action.pause_followup == &"":
		if first != 0 or last != 0:
			findings.append("has pause frames without a pause followup")
		return findings
	if first < 1 or first > last:
		findings.append("pause frames %d-%d are not a window after the Cancel frame" % [first, last])
	if action.is_finisher():
		findings.append("has a pause followup, but has no cancel frame to count from")
	return findings


## The frame before the landing hit is repeated until the ground is reached, so nothing may move on it.
static func check_plunge(action: ActionData) -> Array[String]:
	if not action.is_plunge:
		return []
	var landing: HitData = null
	for hit: HitData in action.hits:
		if hit != null and (landing == null or hit.first_frame >= landing.first_frame):
			landing = hit
	var falling_until: int = 0
	for hit: HitData in action.hits:
		if hit != null and landing != null and hit.group != landing.group:
			falling_until = maxi(falling_until, hit.last_frame)
	if falling_until == 0:
		return ["plunge has one hit group, needs one for the fall and one for the landing"]
	var findings: Array[String] = []
	if not action.is_air:
		findings.append("plunge is not an air action")
	if falling_until >= landing.first_frame and landing.first_frame > action.startup_frames + 1:
		findings.append("landing hit starts at frame %d, the hits before end at %d" % [
			landing.first_frame, falling_until])
	if landing.last_frame != action.last_active_frame():
		findings.append("landing hit ends at frame %d, Active at %d" % [
			landing.last_frame, action.last_active_frame()])
	var held: int = landing.first_frame - 1
	if held <= action.startup_frames:
		findings.append("has no active frame before the landing hit")
	else:
		findings.append_array(_check_held_frame(action, held))
	return findings


static func _check_held_frame(action: ActionData, held: int) -> Array[String]:
	var findings: Array[String] = []
	if not action.motion_keys.is_empty() and action.motion_keys[-1].x > held:
		findings.append("motion runs until frame %s, the fall holds frame %d" % [
			_number(action.motion_keys[-1].x), held])
	var path: HitPathData = action.path
	# Unequal arrays are reported by ActionRules and cannot be read.
	if path == null or path.frames.is_empty() or path.grips.size() != path.frames.size() \
			or path.directions.size() != path.frames.size():
		return findings
	if not path.grip_at(held - 1).is_equal_approx(path.grip_at(held)) \
			or not path.direction_at(held - 1).is_equal_approx(path.direction_at(held)):
		findings.append("path moves on frame %d, which is held during the fall" % held)
	return findings


static func check_absorb(action: ActionData) -> Array[String]:
	var first: int = action.absorb_first_frame
	var last: int = action.absorb_last_frame
	var share: float = action.absorb_damage_share
	if first == 0 and last == 0 and share == 1.0:
		return []
	var findings: Array[String] = []
	# The stance waits for the blow; once the weapon strikes, it is over.
	var end: int = action.last_active_frame()
	for hit: HitData in action.hits:
		if hit != null:
			end = mini(end, hit.first_frame - 1)
	if first < 1 or first > last or last > end:
		findings.append("absorb frames %d-%d are not inside 1-%d, before the first hit" % [first, last, end])
	if share < 0.0 or share >= 1.0:
		findings.append("absorb damage share %s, must be from 0 to below 1" % _number(share))
	return findings


static func _number(value: float) -> String:
	return String.num(value, 2)
