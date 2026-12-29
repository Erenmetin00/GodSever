class_name CancelMatrix extends RefCounted
## Combat Design 5.3 for every commitment tag, kind of interruption and frame, with I-03 and I-04 of the plan.
## Written again from the tables instead of asking ActionRunner, so both would have to be wrong in the same way.

const KINDS := ActionRunner.Cancel
const TAGS := ActionData.Commitment
## Startup, active, recovery, cancel. Real Greatsword shapes and the two extremes for Cancel.
const SHAPES: Array[Array] = [[12, 4, 22, 22], [20, 5, 28, 32], [15, 5, 28, 26], [6, 3, 15, 10], [9, 5, 24, 38]]


## `make_runner` returns a new ActionRunner. `ticks` is the number of ticks per authored frame.
static func check(make_runner: Callable, ticks: int) -> Array[String]:
	var findings: Array[String] = []
	for shape: Array in SHAPES:
		for tag: ActionData.Commitment in TAGS.values():
			for variant: int in 8:
				var action: ActionData = make_action(shape, tag, variant & 1 != 0, variant & 2 != 0)
				var runner: ActionRunner = make_runner.call()
				findings.append_array(_check_action(runner, action, variant & 4 != 0, ticks))
				runner.free()
	return findings


static func make_action(shape: Array, tag: ActionData.Commitment, finisher: bool, launcher: bool) -> ActionData:
	var action := ActionData.new()
	action.id = &"%s%s%s" % [TAGS.find_key(tag), "_finisher" if finisher else "", "_launcher" if launcher else ""]
	action.startup_frames = shape[0]
	action.active_frames = shape[1]
	action.recovery_frames = shape[2]
	action.cancel_frame = ActionData.FINISHER if finisher else shape[3] as int
	action.commitment = tag
	var hit := HitData.new()
	hit.flags = HitData.FLAG_LAUNCH if launcher else 0
	action.hits = [hit]
	return action


static func _check_action(runner: ActionRunner, action: ActionData, connects: bool, ticks: int) -> Array[String]:
	var findings: Array[String] = []
	runner.request(action)
	for tick: int in action.total_frames() * ticks:
		# The frame that the coming tick belongs to.
		var frame: int = tick / ticks + 1
		var has_hit: bool = connects and tick > action.startup_frames * ticks
		for kind: ActionRunner.Cancel in KINDS.values():
			if runner.can_cancel(kind) != is_legal(action, kind, frame, has_hit):
				findings.append("%s S%d A%d C%d %s frame %d (tick %d, %s): %s" % [action.id, action.startup_frames,
					action.active_frames, action.cancel_frame, KINDS.find_key(kind), frame, tick,
					"connected" if has_hit else "no hit", "allowed" if runner.can_cancel(kind) else "refused"])
		runner.advance(1.0 / ticks)
		if connects and tick == action.startup_frames * ticks:
			runner.mark_connected()
	for kind: ActionRunner.Cancel in KINDS.values():
		if not runner.can_cancel(kind):
			findings.append("%s: %s still refused after Total" % [action.id, KINDS.find_key(kind)])
	return findings


static func is_legal(action: ActionData, kind: ActionRunner.Cancel, frame: int, has_hit: bool) -> bool:
	var active_end: int = action.startup_frames + action.active_frames
	if frame > action.startup_frames and frame <= active_end:
		return false
	var is_finisher: bool = action.cancel_frame == -1
	var from_cancel: bool = not is_finisher and frame >= action.cancel_frame
	var after_8: bool = frame >= active_end + 9
	match [kind, action.commitment]:
		[KINDS.DASH, TAGS.FREE], [KINDS.GUARD, TAGS.FREE]:
			return true
		[KINDS.DASH, TAGS.FIRM], [KINDS.GUARD, TAGS.FIRM]:
			return frame + 4 <= action.startup_frames or (after_8 if is_finisher else from_cancel)
		[KINDS.DASH, TAGS.COMMIT], [KINDS.GUARD, TAGS.COMMIT]:
			return after_8
		[KINDS.JUMP, TAGS.FIRM]:
			var is_launcher: bool = action.hits[0].flags & HitData.FLAG_LAUNCH != 0
			return has_hit and (from_cancel or (is_launcher and frame > active_end))
		[KINDS.JUMP, TAGS.COMMIT]:
			return false
		[KINDS.ART, TAGS.COMMIT]:
			return after_8 if is_finisher else from_cancel
	return from_cancel
