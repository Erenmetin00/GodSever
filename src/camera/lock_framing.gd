class_name LockFraming extends RefCounted
## Turns the view so that player and locked target are both visible.
## A view is a Vector2 in radians: x = yaw, y = pitch. There is no third value, so it cannot roll.
## The player is always in the centre; the target is moved off-centre by at most the angle between
## the view direction and the direction from pivot to target.

## Looks down past the player by this much, otherwise he would hide the target. Provisional.
const TILT_DEG: float = 15.0
## Within this horizontal distance the direction to the target is noise: the yaw rests. Provisional.
const DEAD_RADIUS_M: float = 0.75
## From this horizontal distance on the view turns at full speed. Provisional.
const FULL_RADIUS_M: float = 2.5
## Share of half the field of view in which the target must stay despite the manual offset.
const SAFE_VIEW: float = 0.9

var _config: CameraConfig
var _offset: Vector2 = Vector2.ZERO


func _init(config: CameraConfig) -> void:
	_config = config


## For a new target or after the lock ends.
func reset() -> void:
	_offset = Vector2.ZERO


## Turns the view towards the ideal one. `look` moves the manual offset, already as yaw and pitch.
func advance(view: Vector2, to_target: Vector3, look: Vector2, fov_deg: float, delta: float) -> Vector2:
	var limit: Vector2 = offset_limit(_config, fov_deg)
	var previous: Vector2 = _offset
	_offset = (_offset + look).clamp(-limit, limit)
	# Manual motion acts at once. Only the automatic part is smoothed.
	var next: Vector2 = view + _offset - previous
	var goal: Vector2 = goal_view(next, to_target, fov_deg)
	var rate: float = _config.lock_turn_speed
	# Nobody could follow a faster turn, for example after a target flew overhead.
	var max_step: float = deg_to_rad(_config.stick_speed_deg) * delta
	var horizontal: float = Vector2(to_target.x, to_target.z).length()
	var yaw_rate: float = rate * smoothstep(DEAD_RADIUS_M, FULL_RADIUS_M, horizontal)
	next.x += clampf(angle_difference(next.x, goal.x) * damp(yaw_rate, delta), -max_step, max_step)
	next.y += clampf((goal.y - next.y) * damp(rate, delta), -max_step, max_step)
	return next


## Ideal view including the manual offset. Keeps the yaw if the target has no usable direction.
func goal_view(view: Vector2, to_target: Vector3, fov_deg: float) -> Vector2:
	var horizontal: float = Vector2(to_target.x, to_target.z).length()
	var yaw: float = view.x
	if horizontal > DEAD_RADIUS_M:
		yaw = atan2(-to_target.x, -to_target.z) + _offset.x
	# The lower bound keeps the elevation continuous when the target crosses the vertical axis.
	var elevation: float = atan2(to_target.y, maxf(horizontal, DEAD_RADIUS_M))
	var half_view: float = deg_to_rad(fov_deg) * 0.5 * SAFE_VIEW
	var pitch: float = elevation - deg_to_rad(TILT_DEG) + _offset.y
	pitch = clampf(pitch, elevation - half_view, elevation + half_view)
	return Vector2(yaw, clampf(pitch, deg_to_rad(_config.min_pitch_deg), deg_to_rad(_config.max_pitch_deg)))


## The manual offset may move the view by this share of its width and height.
static func offset_limit(config: CameraConfig, fov_deg: float) -> Vector2:
	var vertical: float = deg_to_rad(fov_deg)
	var horizontal: float = 2.0 * atan(tan(vertical * 0.5) * TargetScoring.REFERENCE_ASPECT)
	return Vector2(horizontal, vertical) * config.lock_manual_offset


## Share of the remaining way covered in delta. Two half steps give the same as one whole step.
static func damp(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)
