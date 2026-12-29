class_name CameraCollision extends RefCounted
## Finds places for pivot and camera that are free of geometry on layer 5.
## Everything is a sphere sweep starting from a place known to be free, so the camera can neither
## end inside geometry nor jump behind it, however thin it is.

const BLOCKER_MASK: int = 1 << 4
## Distance kept from every contact, larger than the precision of the engine's sweep.
const MARGIN_M: float = 0.01
const PUSH_ATTEMPTS: int = 8

var _config: CameraConfig
var _shape := SphereShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()
var _full_radius: float
## Smallest sphere that still contains the near plane.
var _tight_radius: float
var _pivot_radius: float
var _last_pivot: Vector3
var _has_last_pivot: bool = false


func _init(config: CameraConfig, near_plane_reach: float) -> void:
	_config = config
	_tight_radius = near_plane_reach + MARGIN_M
	_full_radius = maxf(config.collision_radius_m, _tight_radius)
	_pivot_radius = _full_radius
	_query.shape = _shape
	_query.collision_mask = BLOCKER_MASK


## Distance from the camera to the corners of its near plane.
static func near_plane_reach(near: float, fov_deg: float, aspect: float) -> float:
	var half_height: float = near * tan(deg_to_rad(fov_deg) * 0.5)
	return Vector3(half_height * aspect, half_height, near).length()


## Free point as close as possible to pivot_height_m above the feet.
func solve_pivot(space: PhysicsDirectSpaceState3D, feet: Vector3) -> Vector3:
	var start: Vector3 = feet + Vector3.UP * _config.pivot_height_m * _config.pivot_start_share
	for radius: float in [_full_radius, _tight_radius]:
		var body: Vector3 = _push_out(space, start, radius)
		if not body.is_finite():
			continue
		_pivot_radius = radius
		var rise: float = _config.pivot_height_m * (1.0 - _config.pivot_start_share)
		_last_pivot = body + Vector3.UP * _sweep(space, body, Vector3.UP, rise, radius)
		_has_last_pivot = true
		return _last_pivot
	# The target is stuck inside geometry. The last good place is better than a view into a wall.
	return _last_pivot if _has_last_pivot else feet + Vector3.UP * _config.pivot_height_m


## Point at `share` of the way from `pivot` to `goal`, or in front of the first obstacle on it.
func slide(space: PhysicsDirectSpaceState3D, pivot: Vector3, goal: Vector3, share: float) -> Vector3:
	var way: Vector3 = goal - pivot
	var length: float = way.length()
	if length < MARGIN_M:
		return pivot
	return pivot + way / length * minf(_sweep(space, pivot, way / length, length, _pivot_radius), length * share)


## Largest distance up to `wanted` at which the camera is free and sees the pivot.
func free_distance(space: PhysicsDirectSpaceState3D, pivot: Vector3, direction: Vector3, wanted: float) -> float:
	if not _is_free(space, pivot, _tight_radius):
		return 0.0
	var distance: float = _sweep(space, pivot, direction, wanted, _pivot_radius)
	if distance < _config.min_distance_m:
		# Very close to the player, distance is worth more than comfortable clearance.
		var reach: float = minf(wanted, _config.min_distance_m)
		distance = maxf(distance, _sweep(space, pivot, direction, reach, _tight_radius))
	return distance


## Like free_distance, but reduced early when something is about to come into the way. It makes the
## camera glide in front of a pillar instead of jumping. Only a wish: free_distance stays the limit.
func anticipated_distance(space: PhysicsDirectSpaceState3D, pivot: Vector3, direction: Vector3, free: float) -> float:
	var result: float = free
	for angle: float in _config.feeler_angles_deg:
		var beside: float = free_distance(space, pivot, direction.rotated(Vector3.UP, deg_to_rad(angle)), free)
		result = minf(result, lerpf(beside, free, absf(angle) / _config.feeler_reach_deg))
	return result


func _sweep(space: PhysicsDirectSpaceState3D, from: Vector3, direction: Vector3, length: float, radius: float) -> float:
	_prepare(from, radius)
	_query.motion = direction * length
	var safe: float = space.cast_motion(_query)[0]
	return length if safe >= 1.0 else maxf(safe * length - MARGIN_M, 0.0)


func _is_free(space: PhysicsDirectSpaceState3D, position: Vector3, radius: float) -> bool:
	_prepare(position, radius)
	return space.intersect_shape(_query, 1).is_empty()


## The engine's sweep ignores bodies it already touches at the start, so the start has to be freed
## first. Returns Vector3.INF if there is no free place nearby.
func _push_out(space: PhysicsDirectSpaceState3D, from: Vector3, radius: float) -> Vector3:
	var position: Vector3 = from
	for attempt: int in PUSH_ATTEMPTS:
		_prepare(position, radius)
		var contact: Dictionary = space.get_rest_info(_query)
		if contact.is_empty():
			return position if _is_free(space, position, radius) else Vector3.INF
		var normal: Vector3 = contact["normal"]
		var point: Vector3 = contact["point"]
		position += normal * (radius + MARGIN_M - (position - point).dot(normal))
	return Vector3.INF


func _prepare(position: Vector3, radius: float) -> void:
	_shape.radius = radius
	_query.transform = Transform3D(Basis.IDENTITY, position)
	_query.motion = Vector3.ZERO
