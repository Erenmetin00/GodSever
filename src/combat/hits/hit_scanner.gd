class_name HitScanner extends Node
## Finds the actors a weapon passes through (Technical Architecture 6.5).
##
## One cheap query asks whether an enemy is near at all. Only then the weapon capsule is tested along its path.
## Targets are taken where they stand at the end of the tick; the attacker's own movement is interpolated.

const MAX_RESULTS: int = 64
const MAX_CONTACTS: int = 8
## Hurtboxes in the physics space may be one tick old, and nobody moves farther than this in a tick.
const STALE_MARGIN_M: float = 1.5
## Same tolerance as ActionRunner, so both agree which frame a tick played.
const EPSILON: float = ActionRunner.EPSILON
## Half-width of the difference that measures the weapon's movement, frames.
const DIRECTION_STEP: float = 0.05
const NO_GROUP: int = -1

## Hit group -> instance ids of the actors it already met.
var _struck: Dictionary[int, PackedInt64Array] = {}
var _first_group: int = NO_GROUP

var _weapon := CapsuleShape3D.new()
var _surroundings := SphereShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()
var _fitted: HitPathData
var _reach: float = 0.0

# Only valid during scan().
var _actor: CombatActor
var _action: ActionData
var _from_elapsed: float
var _to_elapsed: float
var _from_pose: Transform3D
var _to_pose: Transform3D
## Hurtboxes near the weapon whose actors can still be hit by the current group.
var _open: Dictionary[RID, CombatActor] = {}


func _init() -> void:
	_query.collide_with_areas = true
	_query.collide_with_bodies = false
	_query.collision_mask = CombatActor.HURTBOX_LAYER


## Forgets who was already hit. Called when an action starts.
func begin(_new_action: ActionData) -> void:
	_struck.clear()
	_first_group = NO_GROUP


## Sweeps the path between two elapsed frame counts and appends one event per new target and hit group.
## `from_transform` and `to_transform` are the actor's poses at these moments.
func scan(actor: CombatActor, action: ActionData, from_elapsed: float, to_elapsed: float,
		from_transform: Transform3D, to_transform: Transform3D, events: Array[HitEvent]) -> void:
	if action.path == null:
		return
	_actor = actor
	_action = action
	_from_elapsed = from_elapsed
	_to_elapsed = to_elapsed
	_from_pose = from_transform
	_to_pose = to_transform
	# A first hit that was dodged does not make the next one a later hit.
	if not actor.runner.has_connected():
		_first_group = NO_GROUP
	for hit: HitData in action.hits:
		# "Active 13-16" is the time from 12 to 16 elapsed frames.
		var first: float = maxf(from_elapsed, hit.first_frame - 1.0)
		var last: float = minf(to_elapsed, hit.last_frame)
		if last - first > EPSILON:
			_sweep(hit, first, last, events)
	_open.clear()
	_actor = null
	_action = null


func _sweep(hit: HitData, first: float, last: float, events: Array[HitEvent]) -> void:
	_fit(_action.path)
	var space: PhysicsDirectSpaceState3D = _actor.get_world_3d().direct_space_state
	var closed: Array[RID] = _look_around(space, hit.group)
	if _open.is_empty():
		return
	_query.shape = _weapon
	_query.exclude = closed
	var poses: Array[Transform3D] = []
	var frames: PackedFloat64Array = ScanPose.sample_frames(_action.path, first, last, _own_travel_per_frame(), poses)
	for i: int in frames.size():
		var frame: float = frames[i]
		_query.transform = _pose_at(frame) * poses[i]
		var found: Array[CombatActor] = _touched(space)
		for defender: CombatActor in found:
			events.append(_event(space, hit, defender, frame))
			_close(defender, hit.group, closed)
		if _open.is_empty():
			return
		if not found.is_empty():
			_query.exclude = closed


func _fit(path: HitPathData) -> void:
	if path != _fitted:
		_fitted = path
		ScanPose.fit(_weapon, path)
		_reach = ScanPose.outer_radius(path)


## Fills _open and returns the hurtboxes nearby that must be ignored.
func _look_around(space: PhysicsDirectSpaceState3D, group: int) -> Array[RID]:
	_open.clear()
	var closed: Array[RID] = []
	_surroundings.radius = _reach + STALE_MARGIN_M + _from_pose.origin.distance_to(_to_pose.origin)
	_query.shape = _surroundings
	_query.transform = Transform3D(Basis.IDENTITY, _to_pose.origin)
	_query.exclude = closed
	for result: Dictionary in space.intersect_shape(_query, MAX_RESULTS):
		var area: Area3D = result["collider"] as Area3D
		var defender: CombatActor = actor_of(area)
		if _can_hit(defender, group):
			# Moves of this tick reach the physics space only later otherwise.
			area.force_update_transform()
			_open[area.get_rid()] = defender
		else:
			closed.append(area.get_rid())
	return closed


## The actor a hurtbox belongs to, null if there is none.
static func actor_of(area: Area3D) -> CombatActor:
	if area == null:
		return null
	if area.owner is CombatActor:
		return area.owner as CombatActor
	var node: Node = area.get_parent()
	while node != null and node is not CombatActor:
		node = node.get_parent()
	return node as CombatActor


func _can_hit(defender: CombatActor, group: int) -> bool:
	if defender == null or defender == _actor or defender.team == _actor.team or defender.is_dead():
		return false
	return not _struck.has(group) or defender.get_instance_id() not in _struck[group]


## Actors at the current query pose, nearest first; the scene tree decides ties, so the order can be repeated.
func _touched(space: PhysicsDirectSpaceState3D) -> Array[CombatActor]:
	var found: Array[CombatActor] = []
	for result: Dictionary in space.intersect_shape(_query, MAX_RESULTS):
		var defender: CombatActor = _open.get(result["rid"])
		if defender != null and defender not in found:
			found.append(defender)
	if found.size() > 1:
		found.sort_custom(_is_nearer)
	return found


func _is_nearer(a: CombatActor, b: CombatActor) -> bool:
	var to_a: float = _to_pose.origin.distance_squared_to(a.global_position)
	var to_b: float = _to_pose.origin.distance_squared_to(b.global_position)
	return b.is_greater_than(a) if is_equal_approx(to_a, to_b) else to_a < to_b


func _close(defender: CombatActor, group: int, closed: Array[RID]) -> void:
	var struck: PackedInt64Array = _struck.get(group, PackedInt64Array())
	struck.append(defender.get_instance_id())
	_struck[group] = struck
	for rid: RID in _open.keys():
		if _open[rid] == defender:
			_open.erase(rid)
			closed.append(rid)


func _event(space: PhysicsDirectSpaceState3D, hit: HitData, defender: CombatActor, frame: float) -> HitEvent:
	if _first_group == NO_GROUP:
		_first_group = hit.group
	var event := HitEvent.new()
	event.attacker = _actor
	event.defender = defender
	event.action = _action
	event.request = HitRequest.new()
	event.request.hit = hit
	event.request.is_later_hit = hit.group != _first_group
	event.position = _contact_point(space, defender)
	event.direction = _direction_at(frame, event.position)
	return event


## Point on the defender's surface at the current query pose.
func _contact_point(space: PhysicsDirectSpaceState3D, defender: CombatActor) -> Vector3:
	var before: Array[RID] = _query.exclude
	var others: Array[RID] = before.duplicate()
	for rid: RID in _open:
		if _open[rid] != defender:
			others.append(rid)
	_query.exclude = others
	# Pairs: on the weapon, on the defender.
	var points: Array[Vector3] = space.collide_shape(_query, MAX_CONTACTS)
	_query.exclude = before
	return points[1] if points.size() > 1 else _query.transform.origin


## Movement of the weapon point next to `point`.
func _direction_at(frame: float, point: Vector3) -> Vector3:
	var path: HitPathData = _action.path
	var local: Vector3 = _pose_at(frame).affine_inverse() * point
	var along: float = clampf((local - path.grip_at(frame)).dot(path.direction_at(frame)), path.handle_m, path.length_m)
	var movement: Vector3 = _weapon_point(frame + DIRECTION_STEP, along) - _weapon_point(frame - DIRECTION_STEP, along)
	return movement.normalized() if movement.length() > 0.0001 else -_to_pose.basis.z.normalized()


func _weapon_point(frame: float, along: float) -> Vector3:
	return _pose_at(frame) * (_action.path.grip_at(frame) + _action.path.direction_at(frame) * along)


func _pose_at(frame: float) -> Transform3D:
	return _from_pose.interpolate_with(_to_pose, inverse_lerp(_from_elapsed, _to_elapsed, frame))


func _own_travel_per_frame() -> float:
	var turn: float = _from_pose.basis.get_rotation_quaternion().angle_to(_to_pose.basis.get_rotation_quaternion())
	return (_from_pose.origin.distance_to(_to_pose.origin) + turn * _reach) / (_to_elapsed - _from_elapsed)
