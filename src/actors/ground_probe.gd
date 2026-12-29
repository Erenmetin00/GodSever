class_name GroundProbe extends RefCounted
## Feels for steps and ledges around a body. Helper of Motor; reads the world and climbs steps, never writes velocity.

## Geometric tolerance for probes, not a tuning value.
const PROBE_M := 0.02
const ANGLE_TOLERANCE := 0.01
## Contact normals of flat surfaces are exact to far less than this.
const EDGE_ANGLE := 0.05
const MAX_CONTACTS := 4
## Halvings while looking for a ledge; the rest error is a few millimetres.
const LEDGE_SEARCH_STEPS := 6

var _body: CharacterBody3D
var _config: MovementConfig


func _init(body: CharacterBody3D, config: MovementConfig) -> void:
	_body = body
	_config = config


## Follows a fall frame by frame. Walls take away the speed towards them, as they do in the real fall.
func frames_until_landing(fall: Vector3, limit: float) -> float:
	var at: Transform3D = _body.global_transform
	var second: float = CombatClock.frames_to_seconds(1.0)
	var hit := KinematicCollision3D.new()
	for frame: int in ceili(limit):
		var vertical: Vector2 = Motor.integrate_vertical(fall.y, second, _config)
		fall.y = vertical.y
		var motion := Vector3(fall.x * second, vertical.x, fall.z * second)
		if _body.test_move(at, motion, hit, _body.safe_margin, false, MAX_CONTACTS):
			for i: int in hit.get_collision_count():
				if is_walkable(hit.get_normal(i)):
					var frames: float = frame + hit.get_travel().length() / motion.length()
					return frames if frames <= limit else INF
			motion = hit.get_travel()
			fall = Vector3(0.0, fall.y, 0.0)
		at = at.translated(motion)
	return INF


## Capsules touch a ledge with their round end, which the engine reports as a wall. Up, forward, down instead;
## the round end then rolls over the edge, which spreads the climb over several ticks.
## Returns the horizontal part of `motion` that was used, zero if there is no step.
func try_step(motion: Vector3) -> Vector3:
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
	if not is_walkable_surface(_surface_behind(hit, _highest_contact(hit), from.origin.y)):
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
		if not is_walkable(normal):
			return true
		var surface: Dictionary = _surface_behind(hit, i, feet_y)
		if is_walkable_surface(surface):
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
	return ray_down(point, _config.step_height_m + PROBE_M * 2.0)


func ray_down(from: Vector3, length: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
			from, from + Vector3.DOWN * length, _body.collision_mask, [_body.get_rid()])
	# Without this a ray starting inside a high ledge would find geometry hidden below it.
	query.hit_from_inside = true
	return _body.get_world_3d().direct_space_state.intersect_ray(query)


func is_walkable_surface(surface: Dictionary) -> bool:
	if surface.is_empty():
		return false
	var normal: Vector3 = surface["normal"]
	# A zero normal means that the ray started inside a body.
	return not normal.is_zero_approx() and is_walkable(normal)


func is_walkable(normal: Vector3) -> bool:
	return normal.angle_to(Vector3.UP) <= _body.floor_max_angle + ANGLE_TOLERANCE


## The largest part of `offset` that keeps ground under a point `margin_m` ahead of the feet.
func stay_on_ground(offset: Vector3, margin_m: float) -> Vector3:
	if offset.is_zero_approx() or _has_ground_ahead(offset, margin_m):
		return offset
	var safe: float = 0.0
	var unsafe: float = 1.0
	for i: int in LEDGE_SEARCH_STEPS:
		var middle: float = (safe + unsafe) * 0.5
		if _has_ground_ahead(offset * middle, margin_m):
			safe = middle
		else:
			unsafe = middle
	return offset * safe


## A drop that walking would follow, a step or a slope, still counts as ground.
func _has_ground_ahead(offset: Vector3, margin_m: float) -> bool:
	var ahead: Vector3 = offset + offset.normalized() * margin_m
	var feet: Vector3 = _body.global_position
	var step: float = _config.step_height_m
	var deepest: float = step + ahead.length() * tan(_body.floor_max_angle) + PROBE_M
	var surface: Dictionary = ray_down(feet + ahead + Vector3.UP * step, step + deepest)
	if surface.is_empty():
		return false
	var normal: Vector3 = surface["normal"]
	if normal.is_zero_approx():
		# The ray started inside something higher than a step. That is a wall, and walls stop the body themselves.
		return true
	var point: Vector3 = surface["position"]
	var slope: float = minf(normal.angle_to(Vector3.UP), _body.floor_max_angle)
	return feet.y - point.y <= step + ahead.length() * tan(slope) + PROBE_M
