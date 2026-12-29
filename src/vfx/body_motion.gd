class_name BodyMotion extends RefCounted
## Pure curves behind ActorBodyView.


## x = lean forward in degrees, y = twist to the left in degrees, z = share of the drive, -1 (wound up) to 1.
static func attack_pose(action: ActionData, elapsed: float, config: BodyMotionConfig) -> Vector3:
	var startup: float = action.startup_frames
	var last_active: float = action.last_active_frame()
	var wind: float = smoothstep(0.0, maxf(startup * 0.7, 1.0), elapsed)
	var follow: float = minf(config.drive_follow_frames, action.active_frames)
	var drive: float = smoothstep(startup - config.drive_lead_frames, startup + follow, elapsed)
	# The weight hangs on for a moment before the body comes up again.
	var settle: float = 1.0 - smoothstep(last_active + action.recovery_frames * 0.15, action.total_frames() * 0.97, elapsed)
	var stance: float = lerpf(-wind, 1.0, drive) * settle
	var weight: float = weight_of(action, config)
	var lean: float = stance * (config.lean_forward_deg if stance > 0.0 else config.lean_back_deg)
	return Vector3(lean, stance * config.twist_deg * swing_side(action), stance) * weight


static func weight_of(action: ActionData, config: BodyMotionConfig) -> float:
	var share: float = FeedbackConfig.strongest_stagger(action) / maxf(config.full_stagger, 0.001)
	return clampf(share, config.min_weight, 1.0)


## 1 = the weapon travels to the left while it hits, -1 = to the right, 0 = straight.
static func swing_side(action: ActionData) -> float:
	if action.path == null or action.path.frames.is_empty():
		return 0.0
	var from: Vector3 = action.path.direction_at(action.startup_frames)
	var to: Vector3 = action.path.direction_at(action.last_active_frame())
	return clampf(from.x - to.x, -1.0, 1.0)


## 0..1: quickly away, stays, comes back at the end.
static func tilt_share(age: float, frames: float, config: BodyMotionConfig) -> float:
	var away: float = 1.0 - pow(1.0 - clampf(age / config.tilt_attack_frames, 0.0, 1.0), 2.0)
	return away * (1.0 - smoothstep(frames * 0.5, frames, age))


## -1..1, changes side every frame and dies away.
static func shake_share(age: float, frames: float) -> float:
	if age >= frames:
		return 0.0
	return cos(PI * age) * (1.0 - age / frames)
