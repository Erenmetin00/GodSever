class_name FramedShot extends RefCounted
## Framed view of two actors from the side, for Sever (Combat Design 6.2). start() and stop() may be called at any
## time; both blend, and stop() may come at any moment, which makes the shot skippable.
##
## The shot only wishes for a view. CameraRig brings it into the picture with its normal collision, so it can never
## look through a wall. Where there is no room for it, and with `motion` 0, the normal camera simply goes on.

## Views from the side of the line attacker to victim; the last two look past the victim. One of them is always at
## most 60 degrees away from where the camera already is.
const ANGLES_DEG: Array[float] = [60.0, -60.0, 120.0, -120.0]

## Accessibility share 0..1: how far the camera follows the shot. 0 = not at all.
var motion: float = 1.0

var _config: CameraConfig
var _attacker: Node3D
var _victim: Node3D
var _is_running: bool = false
var _needs_side: bool = false
var _angle: float = 0.0
var _age_frames: float = 0.0
## 0 = normal view, 1 = shot; linear, weight() eases it.
var _phase: float = 0.0
var _focus: Vector3 = Vector3.ZERO
var _yaw: float = 0.0
## Turn from the normal view to the shot; remembered, so that it never takes the other way round.
var _turn: float = 0.0


func _init(config: CameraConfig) -> void:
	_config = config


func start(attacker: Node3D, victim: Node3D) -> void:
	if motion <= 0.0 or not _is_present(attacker) or not _is_present(victim):
		return
	_attacker = attacker
	_victim = victim
	_is_running = true
	_needs_side = true
	_age_frames = 0.0


## Back to the normal view, also in the middle of the way there. Harmless without a shot.
func stop() -> void:
	_is_running = false


func reset() -> void:
	_is_running = false
	_phase = 0.0


func is_running() -> bool:
	return _is_running


func weight() -> float:
	return smoothstep(0.0, 1.0, _phase) * clampf(motion, 0.0, 1.0)


## Point the shot looks at, between the two.
func focus() -> Vector3:
	return _focus


## Once per rendered frame. `pivot` and `yaw` are those of the normal view.
func advance(space: PhysicsDirectSpaceState3D, collision: CameraCollision, pivot: Vector3, yaw: float, delta: float) -> void:
	if not _is_running and _phase <= 0.0:
		return
	var frames: float = delta * CombatClock.FRAMES_PER_SECOND
	_age_frames += frames
	if _is_running and (_age_frames > _config.shot_max_frames or not _is_present(_attacker) or not _is_present(_victim)):
		stop()
	if _is_running:
		_follow(space, collision, pivot, yaw, delta)
	var length: float = _config.shot_blend_in_frames if _is_running else _config.shot_blend_out_frames
	_phase = move_toward(_phase, 1.0 if _is_running else 0.0, frames / length)
	_turn = _turn_from(yaw)


## Normal view as (yaw, pitch) in, picture out.
func mix_view(view: Vector2) -> Vector2:
	var share: float = weight()
	if share <= 0.0:
		return view
	return Vector2(view.x + _turn_from(view.x) * share, lerpf(view.y, deg_to_rad(_config.shot_pitch_deg), share))


func mix_distance(distance: float) -> float:
	return lerpf(distance, _config.shot_distance_m, weight())


func _follow(space: PhysicsDirectSpaceState3D, collision: CameraCollision, pivot: Vector3, yaw: float, delta: float) -> void:
	var from: Vector3 = _attacker.get_global_transform_interpolated().origin
	var to: Vector3 = _victim.get_global_transform_interpolated().origin
	var middle: Vector3 = (from + to) * 0.5 + Vector3.UP * _config.shot_height_m
	var line: float = _line_yaw(from, to, yaw)
	if _needs_side:
		_needs_side = false
		if not _choose_angle(space, collision, collision.slide(space, pivot, middle, 1.0), line, yaw):
			stop()
			return
		if _phase <= 0.0:
			_focus = middle
			_yaw = line + _angle
			_turn = angle_difference(yaw, _yaw)
	# A second shot right after the first one glides over, and so does a victim that still moves.
	var share: float = LockFraming.damp(_config.shot_follow_rate, delta)
	_focus = _focus.lerp(middle, share)
	_yaw = lerp_angle(_yaw, line + _angle, share)


## The side with the shortest turn, unless another one has clearly more room. False if there is no room at all.
func _choose_angle(space: PhysicsDirectSpaceState3D, collision: CameraCollision, at: Vector3, line: float, yaw: float) -> bool:
	var best: float = -INF
	var is_possible: bool = false
	for degrees: float in ANGLES_DEG:
		var angle: float = deg_to_rad(degrees)
		var back: Vector3 = Basis.from_euler(Vector3(deg_to_rad(_config.shot_pitch_deg), line + angle, 0.0)).z
		var free: float = collision.free_distance(space, at, back, _config.shot_distance_m)
		var rating: float = free / _config.shot_distance_m - absf(angle_difference(yaw, line + angle)) / PI
		if free >= _config.shot_min_distance_m and rating > best:
			best = rating
			_angle = angle
			is_possible = true
	return is_possible


func _turn_from(yaw: float) -> float:
	return _turn + angle_difference(_turn, _yaw - yaw)


func _line_yaw(from: Vector3, to: Vector3, fallback: float) -> float:
	var offset := Vector2(to.x - from.x, to.z - from.z)
	return fallback if offset.is_zero_approx() else atan2(-offset.x, -offset.y)


## Variant, because a freed node cannot be passed as a Node3D.
func _is_present(node: Variant) -> bool:
	return is_instance_valid(node) and (node as Node3D).is_inside_tree()
