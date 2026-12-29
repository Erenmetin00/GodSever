class_name Motor extends Node
## The only writer of CharacterBody3D.velocity. Contract: Combat Design 4, Technical Architecture 6.2.
##
## `velocity` always holds the actor's own speed in its local time. move_and_slide() multiplies by the
## engine's tick delta, so it is given a temporary value that produces the wanted displacement.

var grounded: bool = false

var _body: CharacterBody3D
var _config: MovementConfig
var _probe: GroundProbe


func setup(body: CharacterBody3D, config: MovementConfig) -> void:
	_body = body
	_config = config
	_probe = GroundProbe.new(body, config)


## Exact for constant gravity, also in the tick where the speed changes sign. Returns (displacement, new speed).
static func integrate_vertical(speed: float, seconds: float, config: MovementConfig) -> Vector2:
	var distance: float = 0.0
	var left: float = seconds
	if speed > 0.0:
		var rise: float = minf(left, speed / config.rise_gravity)
		distance += speed * rise - 0.5 * config.rise_gravity * rise * rise
		left -= rise
		if left <= 0.0:
			return Vector2(distance, maxf(speed - config.rise_gravity * rise, 0.0))
		speed = 0.0
	var gravity: float = config.rise_gravity * config.fall_gravity_multiplier
	var fall: float = clampf((speed + config.max_fall_speed) / gravity, 0.0, left)
	distance += speed * fall - 0.5 * gravity * fall * fall
	speed -= gravity * fall
	return Vector2(distance + speed * (left - fall), speed)


static func speed_for_height(height: float, gravity: float) -> float:
	return sqrt(2.0 * gravity * height)


static func horizontal_of(value: Vector3) -> Vector3:
	return Vector3(value.x, 0.0, value.z)


## Turns the body towards a direction at the configured rate.
func face(direction: Vector3, frames: float) -> void:
	if direction.is_zero_approx():
		return
	var wanted: float = atan2(-direction.x, -direction.z)
	var step: float = deg_to_rad(_config.turn_speed_deg) * CombatClock.frames_to_seconds(frames)
	_body.rotation.y = rotate_toward(_body.rotation.y, wanted, step)


func run(target: Vector3, frames: float) -> void:
	var step: float = _config.run_speed / _config.acceleration_frames * frames
	_move_ground(_accelerate(target, step, frames))


## With no input the momentum is kept; there is no air drag in the design.
func fly(target: Vector3, frames: float) -> void:
	var step: float = _config.run_speed / _config.air_acceleration_frames * frames
	var motion: Vector3 = _accelerate(horizontal() if target.is_zero_approx() else target, step, frames)
	var vertical: Vector2 = integrate_vertical(_body.velocity.y, CombatClock.frames_to_seconds(frames), _config)
	_body.velocity.y = vertical.y
	motion.y = vertical.x
	_move_air(motion)


## Moves by a given displacement without gravity, used by dashes. `speed` is what a following state inherits.
func glide(direction: Vector3, distance: float, speed: float) -> void:
	_body.velocity = direction * speed
	if grounded:
		_move_ground(direction * distance)
	else:
		_move_air(direction * distance)


## Moves by a given horizontal displacement while the vertical speed stays as it is: knockback, separation, shoves.
func slide_by(offset: Vector3) -> void:
	offset.y = 0.0
	if grounded:
		_move_ground(offset)
		return
	var kept: Vector3 = _body.velocity
	_slide(offset)
	grounded = _body.is_on_floor() and kept.y <= 0.0
	_body.velocity = horizontal_of(kept) if grounded else kept


## Horizontal displacement as in slide_by(), plus `fall_frames` of gravity when in the air.
func carry(offset: Vector3, fall_frames: float) -> void:
	if grounded:
		_move_ground(offset)
		return
	var vertical: Vector2 = integrate_vertical(
			_body.velocity.y, CombatClock.frames_to_seconds(fall_frames), _config)
	_body.velocity.y = vertical.y
	_move_air(offset + Vector3.UP * vertical.x)


## Like carry() in the air, but falls at a fixed speed instead of accelerating.
func plunge(offset: Vector3, speed: float, fall_frames: float) -> void:
	_body.velocity.y = -speed
	_move_air(offset + Vector3.DOWN * speed * CombatClock.frames_to_seconds(fall_frames))


## Lets momentum die at the rate that stops a run in `over_frames`. Returns the way still covered in this tick;
## the caller decides how much of it is walked.
func brake(over_frames: float, frames: float) -> Vector3:
	return _accelerate(Vector3.ZERO, _config.run_speed / over_frames * frames, frames)


## The part of `offset` that keeps firm ground `margin_m` ahead. Unchanged in the air.
func stop_at_ledge(offset: Vector3, margin_m: float) -> Vector3:
	return _probe.stay_on_ground(offset, margin_m) if grounded else offset


## Upward speed whose apex is `height_m` higher.
func launch(height_m: float) -> void:
	jump(speed_for_height(height_m, _config.rise_gravity))


## Stops rising or falling. Gravity starts again from rest.
func hold_height() -> void:
	_body.velocity.y = 0.0


## Turns at once, for contacts where the pose must be right in the same tick.
func turn_to(direction: Vector3) -> void:
	if not horizontal_of(direction).is_zero_approx():
		_body.rotation.y = atan2(-direction.x, -direction.z)


## Small horizontal correction that leaves velocity alone, used to keep bodies apart. Walls still stop it.
func nudge(offset: Vector3) -> void:
	if not offset.is_zero_approx():
		_body.move_and_collide(offset)


func jump(speed: float) -> void:
	_body.velocity.y = speed
	grounded = false


func set_horizontal(value: Vector3) -> void:
	_body.velocity = Vector3(value.x, _body.velocity.y, value.z)


func stop() -> void:
	_body.velocity = Vector3.ZERO


func horizontal() -> Vector3:
	return horizontal_of(_body.velocity)


## Authored frames until this fall ends on ground, INF if that takes longer than `limit`. Assumes that the horizontal
## speed stays as it is.
func frames_until_landing(limit: float) -> float:
	if grounded:
		return 0.0
	return INF if _body.velocity.y > 0.0 else _probe.frames_until_landing(_body.velocity, limit)


## Looks for ground after spawning or teleporting. The engine's floor flag is stale then, so it is rebuilt first.
func probe_ground() -> void:
	var kept: Vector3 = _body.velocity
	_body.velocity = Vector3.ZERO
	_body.move_and_slide()
	_body.apply_floor_snap()
	grounded = _body.is_on_floor()
	_body.velocity = kept


func _accelerate(target: Vector3, step: float, frames: float) -> Vector3:
	var before: Vector3 = horizontal()
	var after: Vector3 = before.move_toward(target, step)
	set_horizontal(after)
	# The mean of both speeds keeps the distance independent of the tick rate.
	return (before + after) * 0.5 * CombatClock.frames_to_seconds(frames)


func _move_air(motion: Vector3) -> void:
	var wanted: Vector3 = _body.velocity
	_slide(motion)
	grounded = _body.is_on_floor() and wanted.y <= 0.0
	_body.velocity = _without_blocked_air_speed(wanted)


func _move_ground(motion: Vector3) -> void:
	var wanted: Vector3 = horizontal()
	# Fast motion must still reach the ground on the steepest allowed slope.
	_body.floor_snap_length = maxf(_config.step_height_m, motion.length() * tan(_body.floor_max_angle)) + GroundProbe.PROBE_M
	var remaining: Vector3 = motion
	for i: int in _body.max_slides:
		var climbed: Vector3 = _probe.try_step(remaining)
		if climbed.is_zero_approx():
			break
		remaining -= climbed
	if remaining.is_zero_approx() and not motion.is_zero_approx():
		grounded = true
	else:
		_slide(remaining)
		wanted = _without_wall_speed(wanted)
		grounded = _body.is_on_floor() or _follow_ground()
	_body.velocity = wanted


func _slide(motion: Vector3) -> void:
	_body.velocity = motion / _body.get_physics_process_delta_time()
	_body.move_and_slide()


## Keeps contact while the round end rolls over the edge of a low step, going up or down.
func _follow_ground() -> bool:
	var feet: Vector3 = _body.global_position
	var surface: Dictionary = _probe.ray_down(
			feet + Vector3.UP * _config.step_height_m, _config.step_height_m * 2.0 + GroundProbe.PROBE_M)
	if not _probe.is_walkable_surface(surface):
		return false
	var point: Vector3 = surface["position"]
	if point.y < feet.y:
		_body.move_and_collide(Vector3.DOWN * (feet.y - point.y))
	return true


func _contact_normals() -> Array[Vector3]:
	var normals: Array[Vector3] = []
	for i: int in _body.get_slide_collision_count():
		var hit: KinematicCollision3D = _body.get_slide_collision(i)
		for j: int in hit.get_collision_count():
			normals.append(hit.get_normal(j))
	return normals


func _without_wall_speed(value: Vector3) -> Vector3:
	for normal: Vector3 in _contact_normals():
		var side := Vector3(normal.x, 0.0, normal.z)
		if not _probe.is_walkable(normal) and not side.is_zero_approx() and value.dot(side) < 0.0:
			value = value.slide(side.normalized())
	return value


func _without_blocked_air_speed(value: Vector3) -> Vector3:
	if grounded:
		return _without_wall_speed(Vector3(value.x, 0.0, value.z))
	var highest: float = maxf(value.y, 0.0)
	for normal: Vector3 in _contact_normals():
		if value.dot(normal) < 0.0:
			value = value.slide(normal)
	# Grazing an edge must not turn forward speed into extra height.
	value.y = minf(value.y, 0.0 if _body.is_on_ceiling() else highest)
	return value
