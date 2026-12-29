class_name LockFraming extends RefCounted
## Turns the view so that player and locked target are both visible.
## A view is a Vector2 in radians: x = yaw, y = pitch. There is no third value, so it cannot roll.
## The player is always in the centre; the target is moved off-centre by at most the angle between
## the view direction and the direction from pivot to target.

var _config: CameraConfig
var _offset: Vector2 = Vector2.ZERO
## Timed turn after a kill.
var _turn_from: Vector2 = Vector2.ZERO
var _turn_age: float = 0.0
var _turn_frames: float = 0.0


func _init(config: CameraConfig) -> void:
	_config = config


## For a new target or after the lock ends.
func reset() -> void:
	_offset = Vector2.ZERO
	_turn_frames = 0.0


## The next advance() calls turn from `view` to the target in the time the config gives (I-31).
func begin_turn(view: Vector2) -> void:
	_turn_from = view
	_turn_age = 0.0
	_turn_frames = _config.retarget_turn_frames


## Manual offset of the player, x = yaw, y = pitch.
func manual_offset() -> Vector2:
	return _offset


## Turns the view towards the ideal one. `look` moves the manual offset, already as yaw and pitch.
func advance(view: Vector2, to_target: Vector3, look: Vector2, fov_deg: float, delta: float) -> Vector2:
	var limit: Vector2 = offset_limit(_config, fov_deg)
	var previous: Vector2 = _offset
	_offset = (_offset + look).clamp(-limit, limit)
	# Manual motion acts at once. Only the automatic part is smoothed.
	var next: Vector2 = view + _offset - previous
	var goal: Vector2 = goal_view(next, to_target, fov_deg)
	if _turn_frames > 0.0:
		return _advance_turn(goal, _offset - previous, delta)
	var rate: float = _config.lock_turn_speed
	# Nobody could follow a faster turn, for example after a target flew overhead.
	var max_step: float = deg_to_rad(_config.stick_speed_deg) * delta
	var horizontal: float = Vector2(to_target.x, to_target.z).length()
	var yaw_rate: float = rate * smoothstep(_config.lock_dead_radius_m, _config.lock_full_radius_m, horizontal)
	next.x += clampf(angle_difference(next.x, goal.x) * damp(yaw_rate, delta), -max_step, max_step)
	next.y += clampf((goal.y - next.y) * damp(rate, delta), -max_step, max_step)
	return next


## Ideal view including the manual offset. Keeps the yaw if the target has no usable direction.
func goal_view(view: Vector2, to_target: Vector3, fov_deg: float) -> Vector2:
	var horizontal: float = Vector2(to_target.x, to_target.z).length()
	var yaw: float = view.x
	if horizontal > _config.lock_dead_radius_m:
		yaw = atan2(-to_target.x, -to_target.z) + _offset.x
	# The lower bound keeps the elevation continuous when the target crosses the vertical axis.
	var elevation: float = atan2(to_target.y, maxf(horizontal, _config.lock_dead_radius_m))
	var half_view: float = deg_to_rad(fov_deg) * 0.5 * _config.lock_safe_view
	var pitch: float = elevation - deg_to_rad(_config.lock_tilt_deg) + _offset.y
	pitch = clampf(pitch, elevation - half_view, elevation + half_view)
	return Vector2(yaw, clampf(pitch, deg_to_rad(_config.min_pitch_deg), deg_to_rad(_config.max_pitch_deg)))


func _advance_turn(goal: Vector2, look: Vector2, delta: float) -> Vector2:
	_turn_from += look
	_turn_age += delta * CombatClock.FRAMES_PER_SECOND
	var share: float = smoothstep(0.0, _turn_frames, _turn_age)
	if _turn_age >= _turn_frames:
		_turn_frames = 0.0
	return Vector2(lerp_angle(_turn_from.x, goal.x, share), lerpf(_turn_from.y, goal.y, share))


## The manual offset may move the view by this share of its width and height.
static func offset_limit(config: CameraConfig, fov_deg: float) -> Vector2:
	var vertical: float = deg_to_rad(fov_deg)
	var horizontal: float = 2.0 * atan(tan(vertical * 0.5) * TargetScoring.REFERENCE_ASPECT)
	return Vector2(horizontal, vertical) * config.lock_manual_offset


## Share of the remaining way covered in delta. Two half steps give the same as one whole step.
static func damp(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)
