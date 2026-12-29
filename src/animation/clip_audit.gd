class_name ClipAudit extends RefCounted
## Compares clips with the action data they belong to. Nothing is ever stretched or corrected silently: a wrong length
## or a weapon beside its path is a finding (Technical Architecture 6.7; Phase 3 plan, Contracts).

const MAX_GRIP_M: float = 0.05
const MAX_ANGLE_DEG: float = 5.0
## The weapon must be right from this long before the first active frame until this long after the last one.
const FRAMES_BEFORE: float = 1.0
const FRAMES_AFTER: float = 8.0
const LENGTH_TOLERANCE: float = 0.01


## Everything that is wrong with the clip of one action. Empty = good.
static func check(sampler: ClipSampler, action: ActionData) -> Array[String]:
	var clip: StringName = action.animation
	if not sampler.clips.has_animation(clip):
		return ["%s: clip %s is missing" % [action.id, clip]]
	var findings: Array[String] = []
	var frames: float = sampler.frames_of(clip)
	if absf(frames - action.total_frames()) > LENGTH_TOLERANCE:
		findings.append("%s: clip has %.2f frames, the action %d" % [action.id, frames, action.total_frames()])
	var worst: Dictionary = deviation(sampler, action, action.startup_frames - FRAMES_BEFORE,
			minf(action.last_active_frame() + FRAMES_AFTER, action.total_frames()))
	if worst.grip_m > MAX_GRIP_M:
		findings.append("%s: weapon is %.1f cm off at frame %.1f" % [action.id, worst.grip_m * 100.0, worst.grip_frame])
	if worst.angle_deg > MAX_ANGLE_DEG:
		findings.append("%s: weapon is %.1f degrees off at frame %.1f" % [action.id, worst.angle_deg, worst.angle_frame])
	return findings


## Largest distance and angle between socket and path from frame to frame: grip_m, grip_frame, angle_deg, angle_frame.
## A step of 1 looks at the keys of the clip. Between two keys every joint turns by itself, so the weapon leaves a fast
## path a little; the game shows the weapon on the path and HandGrip takes the hands along.
static func deviation(sampler: ClipSampler, action: ActionData, from: float, to: float, step: float = 1.0) -> Dictionary:
	var result: Dictionary = {grip_m = 0.0, grip_frame = from, angle_deg = 0.0, angle_frame = from}
	var frame: float = from
	while frame <= to:
		var grip: float = sampler.grip_at(action.animation, frame).distance_to(action.path.grip_at(frame))
		var angle: float = rad_to_deg(
				sampler.direction_at(action.animation, frame).angle_to(action.path.direction_at(frame)))
		if grip > result.grip_m:
			result.grip_m = grip
			result.grip_frame = frame
		if angle > result.angle_deg:
			result.angle_deg = angle
			result.angle_frame = frame
		frame += step
	return result


## Fewest keys (at most `limit`) whose curve in ActionData.motion_at() stays within `tolerance` of the samples,
## one sample per frame.
static func motion_keys(samples: PackedFloat32Array, tolerance: float = 0.02, limit: int = 10) -> PackedVector2Array:
	var end: int = samples.size() - 1
	while end > 1 and absf(samples[end - 1] - samples[-1]) < 0.001:
		end -= 1
	var chosen: Array[int] = [0, end]
	while true:
		var curve := ActionData.new()
		for frame: int in chosen:
			curve.motion_keys.append(Vector2(frame, snappedf(samples[frame], 0.01)))
		var worst: int = _worst_frame(samples, curve)
		if chosen.size() >= limit or worst in chosen or absf(curve.motion_at(worst) - samples[worst]) <= tolerance:
			return curve.motion_keys
		chosen.append(worst)
		chosen.sort()
	return PackedVector2Array()


static func motion_error(samples: PackedFloat32Array, action: ActionData) -> float:
	return absf(action.motion_at(_worst_frame(samples, action)) - samples[_worst_frame(samples, action)])


static func _worst_frame(samples: PackedFloat32Array, action: ActionData) -> int:
	var worst: int = 0
	for frame: int in samples.size():
		if absf(action.motion_at(frame) - samples[frame]) > absf(action.motion_at(worst) - samples[worst]):
			worst = frame
	return worst
