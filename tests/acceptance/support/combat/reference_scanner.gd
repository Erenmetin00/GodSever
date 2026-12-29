class_name ReferenceScanner extends HitScanner
## Calculates distances instead of asking the physics server. Only knows upright capsules, enough for the tests.

const BODY_M: float = ActorParts.HEIGHT_M - ActorParts.RADIUS_M

## Planted mistakes.
var checks_only_the_end: bool = false
var frame_error: int = 0

## "group/instance id" of everyone hit since begin().
var _done: Dictionary[String, bool] = {}


func begin(_action: ActionData) -> void:
	_done.clear()


func scan(actor: CombatActor, action: ActionData, from_elapsed: float, to_elapsed: float,
		from_transform: Transform3D, to_transform: Transform3D, events: Array[HitEvent]) -> void:
	for hit: HitData in action.hits:
		# Frame n is played while elapsed goes from n - 1 to n.
		var first: float = maxf(from_elapsed, hit.first_frame - 1.0 + frame_error)
		var last: float = minf(to_elapsed, hit.last_frame + frame_error)
		if last <= first:
			continue
		for target: CombatActor in actor.context.opponents_of(actor):
			var key: String = "%d/%d" % [hit.group, target.get_instance_id()]
			if _done.has(key) or not _touches(action.path, target, first, last, from_elapsed, to_elapsed,
					from_transform, to_transform):
				continue
			events.append(_ref_event(actor, target, action, hit))
			_done[key] = true


func _touches(path: HitPathData, target: CombatActor, first: float, last: float, from: float, to: float,
		from_transform: Transform3D, to_transform: Transform3D) -> bool:
	var travel: float = path.tip_at(first).distance_to(path.tip_at(last)) + path.length_m * 0.5
	var steps: int = 1 if checks_only_the_end else ceili(travel / path.radius_m) * 4
	for i: int in range(0 if steps > 1 else 1, steps + 1):
		var frame: float = lerpf(first, last, float(i) / steps)
		var pose: Transform3D = from_transform.interpolate_with(to_transform, inverse_lerp(from, to, frame))
		var grip: Vector3 = pose * (path.grip_at(frame) + path.direction_at(frame) * path.handle_m)
		var feet: Vector3 = target.global_position
		var nearest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
			grip, pose * path.tip_at(frame), feet + Vector3.UP * ActorParts.RADIUS_M, feet + Vector3.UP * BODY_M)
		if nearest[0].distance_to(nearest[1]) <= path.radius_m + ActorParts.RADIUS_M:
			return true
	return false


func _ref_event(actor: CombatActor, target: CombatActor, action: ActionData, hit: HitData) -> HitEvent:
	var event := HitEvent.new()
	event.attacker = actor
	event.defender = target
	event.action = action
	event.request = HitRequest.new()
	event.request.hit = hit
	event.request.is_later_hit = not _done.is_empty()
	event.position = target.global_position + Vector3.UP
	event.direction = Vector3.FORWARD
	return event
