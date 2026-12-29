class_name TargetScoring extends RefCounted
## Pure rules for rating targets (Combat Design 12). No nodes, no physics, no state.

const NOT_ELIGIBLE: float = -1.0
## The view is judged as 16:9, so that targeting does not depend on the size of the window.
const REFERENCE_ASPECT: float = 16.0 / 9.0


## Rating 0..1 for soft targeting, or NOT_ELIGIBLE outside range or angle. Limits are inclusive.
static func soft_score(config: CameraConfig, origin: Vector3, facing: Vector3, input_direction: Vector3,
		view_origin: Vector3, view_forward: Vector3, position: Vector3) -> float:
	var distance: float = origin.distance_to(position)
	var reference: Vector3 = facing if input_direction.is_zero_approx() else input_direction
	var angle: float = ground_angle(reference, position - origin)
	var max_angle: float = deg_to_rad(config.soft_target_angle_deg)
	if _exceeds(distance, config.soft_target_range_m) or _exceeds(angle, max_angle):
		return NOT_ELIGIBLE
	return weighted(config, angle / max_angle, distance / config.soft_target_range_m,
			view_angle(view_origin, view_forward, position) / half_view_angle(config))


## Rating for a new hard lock: like soft targeting, but the view replaces the input direction.
static func lock_score(config: CameraConfig, origin: Vector3, view_origin: Vector3,
		view_forward: Vector3, position: Vector3) -> float:
	var distance: float = origin.distance_to(position)
	var off_centre: float = view_angle(view_origin, view_forward, position)
	var half_view: float = half_view_angle(config)
	if _exceeds(distance, config.lock_break_distance_m) or _exceeds(off_centre, half_view):
		return NOT_ELIGIBLE
	return weighted(config, ground_angle(view_forward, position - origin) / PI,
			distance / config.lock_break_distance_m, off_centre / half_view)


## Rating after a kill (I-31). The angle is the way the camera would have to turn. Limits are inclusive.
static func successor_score(config: CameraConfig, origin: Vector3, view: Vector3, position: Vector3) -> float:
	var distance: float = origin.distance_to(position)
	var angle: float = ground_angle(view, position - origin)
	var max_angle: float = deg_to_rad(config.retarget_angle_deg)
	if _exceeds(distance, config.retarget_distance_m) or _exceeds(angle, max_angle):
		return NOT_ELIGIBLE
	var ratio: float = angle / max_angle
	return weighted(config, ratio, distance / config.retarget_distance_m, ratio)


## Every ratio is 0 at its best and 1 at its limit.
static func weighted(config: CameraConfig, direction_ratio: float, distance_ratio: float, screen_ratio: float) -> float:
	return (config.soft_weight_input * (1.0 - clampf(direction_ratio, 0.0, 1.0))
			+ config.soft_weight_distance * (1.0 - clampf(distance_ratio, 0.0, 1.0))
			+ config.soft_weight_screen * (1.0 - clampf(screen_ratio, 0.0, 1.0)))


## Angle on the ground plane; 0 when one direction has no horizontal part, such as directly overhead.
static func ground_angle(from: Vector3, to: Vector3) -> float:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	if a.is_zero_approx() or b.is_zero_approx():
		return 0.0
	return absf(a.angle_to(b))


static func view_angle(view_origin: Vector3, view_forward: Vector3, position: Vector3) -> float:
	var offset: Vector3 = position - view_origin
	if offset.is_zero_approx() or view_forward.is_zero_approx():
		return 0.0
	return view_forward.angle_to(offset)


## Signed angle to the right of the view direction. Sorting by it gives the order on screen.
static func side_angle(view_origin: Vector3, view_forward: Vector3, position: Vector3) -> float:
	var offset: Vector3 = position - view_origin
	var right: Vector3 = view_forward.cross(Vector3.UP).normalized()
	return atan2(offset.dot(right), offset.dot(view_forward.normalized()))


## Half of the horizontal field of view in radians.
static func half_view_angle(config: CameraConfig) -> float:
	return atan(tan(deg_to_rad(config.fov_deg) * 0.5) * REFERENCE_ASPECT)


## Limits are inclusive; without the tolerance, float noise would decide exactly at the limit.
static func _exceeds(value: float, limit: float) -> bool:
	return value > limit + 0.0001
