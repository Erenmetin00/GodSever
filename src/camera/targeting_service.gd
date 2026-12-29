class_name TargetingService extends Node
## Knows targets and the lock; knows nothing about the camera node.
## `origin` is always the ground position of the player (global_position), as in tick().

signal lock_changed(target: TargetPoint)

## Layer 5: small props stay off it, so they neither move the camera nor break the lock.
const SIGHT_MASK: int = 1 << 4
const FRAME_TOLERANCE: float = 0.001

var config: CameraConfig

var _points: Array[TargetPoint] = []
var _locked: TargetPoint
var _last_origin: Vector3 = Vector3.ZERO
var _occluded_frames: float = 0.0


func _enter_tree() -> void:
	add_to_group(TargetPoint.SERVICE_GROUP)
	for node: Node in get_tree().get_nodes_in_group(TargetPoint.GROUP):
		register(node as TargetPoint)


func register(point: TargetPoint) -> void:
	if point == null or _points.has(point):
		return
	_points.append(point)
	point.defeated.connect(unregister.bind(point))
	point.tree_exiting.connect(unregister.bind(point))


## Also the path for defeated and removed targets. A locked one hands the lock on.
func unregister(point: TargetPoint) -> void:
	if not _points.has(point):
		return
	_points.erase(point)
	point.defeated.disconnect(unregister.bind(point))
	point.tree_exiting.disconnect(unregister.bind(point))
	if point == _locked:
		_set_lock(_find_successor(point))


func locked_target() -> TargetPoint:
	return _locked if is_instance_valid(_locked) else null


## Best soft target for an attack, or null. input_direction is a world direction, may be zero.
func find_soft_target(origin: Vector3, facing: Vector3, input_direction: Vector3, view_origin: Vector3, view_forward: Vector3) -> TargetPoint:
	if config == null:
		return null
	return _best(origin, func(position: Vector3) -> float:
		return TargetScoring.soft_score(config, origin, facing, input_direction, view_origin, view_forward, position))


func toggle_lock(origin: Vector3, view_origin: Vector3, view_forward: Vector3) -> void:
	_last_origin = origin
	if locked_target() != null:
		_set_lock(null)
	elif config != null:
		_set_lock(_best(origin, func(position: Vector3) -> float:
			return TargetScoring.lock_score(config, origin, view_origin, view_forward, position)))


## side: -1 = next target to the left on screen, +1 = right. Stops at the outermost target.
func switch_target(side: int, view_origin: Vector3, view_forward: Vector3) -> void:
	if locked_target() == null or config == null or side == 0:
		return
	var row: Array[TargetPoint] = _screen_row(view_origin, view_forward)
	var next: int = row.find(_locked) + signi(side)
	if next >= 0 and next < row.size():
		_set_lock(row[next])


## Once per physics tick: checks distance, occlusion and defeated targets.
func tick(origin: Vector3, frames: float) -> void:
	_last_origin = origin
	if locked_target() == null or config == null:
		return
	if origin.distance_to(_locked.global_position) > config.lock_break_distance_m:
		_set_lock(null)
		return
	if _has_sight(origin, _locked):
		_occluded_frames = 0.0
		return
	_occluded_frames += frames
	if _occluded_frames >= config.lock_break_occluded_frames - FRAME_TOLERANCE:
		_set_lock(null)


func _set_lock(point: TargetPoint) -> void:
	if point == _locked:
		return
	_locked = point
	_occluded_frames = 0.0
	lock_changed.emit(point)


func _find_successor(fallen: TargetPoint) -> TargetPoint:
	# Outside the tree there is no world left to ask, for example while a level is unloaded.
	if config == null or not config.retarget_on_kill or not is_inside_tree() or not fallen.is_inside_tree():
		return null
	var fallen_position: Vector3 = fallen.global_position
	return _best(_last_origin, func(position: Vector3) -> float:
		return TargetScoring.successor_score(config, _last_origin, fallen_position, position))


## score: Callable(position: Vector3) -> float. Sight is checked last because it costs a ray.
func _best(origin: Vector3, score: Callable) -> TargetPoint:
	var best: TargetPoint = null
	var best_score: float = TargetScoring.NOT_ELIGIBLE
	for point: TargetPoint in _points:
		if not point.is_targetable():
			continue
		var rating: float = score.call(point.global_position)
		if rating > best_score and _has_sight(origin, point):
			best = point
			best_score = rating
	return best


## Everything in front of the view and in reach, from left to right.
func _screen_row(view_origin: Vector3, view_forward: Vector3) -> Array[TargetPoint]:
	var angles: Dictionary[TargetPoint, float] = {}
	for point: TargetPoint in _points:
		var angle: float = TargetScoring.side_angle(view_origin, view_forward, point.global_position)
		if point == _locked or (absf(angle) < PI * 0.5 and _is_reachable(point)):
			angles[point] = angle
	var row: Array[TargetPoint] = []
	row.assign(angles.keys())
	row.sort_custom(func(a: TargetPoint, b: TargetPoint) -> bool:
		# Targets exactly behind each other need a fixed order, or one of them could not be reached.
		if is_equal_approx(angles[a], angles[b]):
			return a.get_instance_id() < b.get_instance_id()
		return angles[a] < angles[b])
	return row


func _is_reachable(point: TargetPoint) -> bool:
	return (point.is_targetable()
			and _last_origin.distance_to(point.global_position) <= config.lock_break_distance_m
			and _has_sight(_last_origin, point))


## Seen from the height of the camera pivot: a ray along the ground would end at every step.
func _has_sight(origin: Vector3, point: TargetPoint) -> bool:
	var from: Vector3 = origin + Vector3.UP * config.pivot_height_m
	var query := PhysicsRayQueryParameters3D.create(from, point.global_position, SIGHT_MASK)
	return point.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
