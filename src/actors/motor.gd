class_name Motor extends Node
## The only writer of CharacterBody3D.velocity. Contract: Combat Design 4, Technical Architecture 6.2.
##
## `velocity` always holds the actor's own speed in its local time. move_and_slide() multiplies by the
## engine's tick delta, so it is given a temporary value that produces the wanted displacement.

## Geometric tolerance for probes, not a tuning value.
const PROBE_M := 0.02
const ANGLE_TOLERANCE := 0.01
## Contact normals of flat surfaces are exact to far less than this.
const EDGE_ANGLE := 0.05
const MAX_CONTACTS := 4

var grounded: bool = false

var _body: CharacterBody3D
var _config: MovementConfig


func setup(body: CharacterBody3D, config: MovementConfig) -> void:
	_body = body
	_config = config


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
	return Vector3(_body.velocity.x, 0.0, _body.velocity.z)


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
	_body.floor_snap_length = maxf(_config.step_height_m, motion.length() * tan(_body.floor_max_angle)) + PROBE_M
	var remaining: Vector3 = motion
	for i: int in _body.max_slides:
		var climbed: Vector3 = _try_step(remaining)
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


## Capsules touch a ledge with their round end, which the engine reports as a wall. Up, forward, down instead;
## the round end then rolls over the edge, which spreads the climb over several ticks.
## Returns the horizontal part of `motion` that was used, zero if there is no step.
func _try_step(motion: Vector3) -> Vector3:
	var from: Transform3D = _body.global_transform
	if motion.is_zero_approx() or not _meets_ledge(from, motion):
		return Vector3.ZERO
	var lifted: Transform3D = _swept(from, Vector3.UP * _config.step_height_m)
	var forward: Transform3D = _swept(lifted, motion)
	var travel: Vector3 = forward.origin - lifted.origin
	travel.y = 0.0
	if travel.dot(motion) <= 0.0 or travel.length() < _body.safe_margin:
		return Vector3.ZERO
	var hit := KinematicCollision3D.new()
	var drop: Vector3 = Vector3.DOWN * (lifted.origin.y - from.origin.y + PROBE_M)
	if not _body.test_move(forward, drop, hit, _body.safe_margin, false, MAX_CONTACTS):
		return Vector3.ZERO
	if not _is_walkable_surface(_surface_behind(hit, _highest_contact(hit), from.origin.y)):
		return Vector3.ZERO
	forward.origin += hit.get_travel()
	_body.global_transform = forward
	return travel


func _swept(from: Transform3D, motion: Vector3) -> Transform3D:
	var hit := KinematicCollision3D.new()
	var blocked: bool = _body.test_move(from, motion, hit)
	return from.translated(hit.get_travel() if blocked else motion)


## A horizontal test on a slope only finds the slope, so the way along the slope is tested as well.
func _meets_ledge(from: Transform3D, motion: Vector3) -> bool:
	var hit := KinematicCollision3D.new()
	if not _body.test_move(from, motion, hit, _body.safe_margin, false, MAX_CONTACTS):
		return false
	if _has_ledge_contact(hit, from.origin.y):
		return true
	var along: Vector3 = motion.slide(hit.get_normal()).normalized() * motion.length()
	return (_body.test_move(from, along, hit, _body.safe_margin, false, MAX_CONTACTS)
			and _has_ledge_contact(hit, from.origin.y))


## The round end meets edges at any angle. Where the surface behind the contact has another normal, it is an edge.
func _has_ledge_contact(hit: KinematicCollision3D, feet_y: float) -> bool:
	for i: int in hit.get_collision_count():
		var normal: Vector3 = hit.get_normal(i)
		if not _is_walkable(normal):
			return true
		var surface: Dictionary = _surface_behind(hit, i, feet_y)
		if _is_walkable_surface(surface):
			var surface_normal: Vector3 = surface["normal"]
			if surface_normal.angle_to(normal) > EDGE_ANGLE:
				return true
	return false


func _highest_contact(hit: KinematicCollision3D) -> int:
	var top: int = 0
	for i: int in hit.get_collision_count():
		if hit.get_position(i).y > hit.get_position(top).y:
			top = i
	return top


## Surface just behind a contact, seen from the highest step that may be climbed. Contact heights are too
## imprecise to start the ray there. A ledge that is too high contains the start of the ray and is refused.
func _surface_behind(hit: KinematicCollision3D, index: int, feet_y: float) -> Dictionary:
	var normal: Vector3 = hit.get_normal(index)
	var point: Vector3 = hit.get_position(index) - Vector3(normal.x, 0.0, normal.z).normalized() * PROBE_M
	point.y = feet_y + _config.step_height_m + PROBE_M
	return _ray_down(point, _config.step_height_m + PROBE_M * 2.0)


## Keeps contact while the round end rolls over the edge of a low step, going up or down.
func _follow_ground() -> bool:
	var feet: Vector3 = _body.global_position
	var surface: Dictionary = _ray_down(feet + Vector3.UP * _config.step_height_m, _config.step_height_m * 2.0 + PROBE_M)
	if not _is_walkable_surface(surface):
		return false
	var point: Vector3 = surface["position"]
	if point.y < feet.y:
		_body.move_and_collide(Vector3.DOWN * (feet.y - point.y))
	return true


func _ray_down(from: Vector3, length: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
			from, from + Vector3.DOWN * length, _body.collision_mask, [_body.get_rid()])
	# Without this a ray starting inside a high ledge would find geometry hidden below it.
	query.hit_from_inside = true
	return _body.get_world_3d().direct_space_state.intersect_ray(query)


func _is_walkable_surface(surface: Dictionary) -> bool:
	if surface.is_empty():
		return false
	var normal: Vector3 = surface["normal"]
	# A zero normal means that the ray started inside a body.
	return not normal.is_zero_approx() and _is_walkable(normal)


func _is_walkable(normal: Vector3) -> bool:
	return normal.angle_to(Vector3.UP) <= _body.floor_max_angle + ANGLE_TOLERANCE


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
		if not _is_walkable(normal) and not side.is_zero_approx() and value.dot(side) < 0.0:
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
