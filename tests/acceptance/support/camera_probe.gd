class_name CameraProbe extends RefCounted
## Decides whether a camera is inside or behind world geometry.

## World and camera blockers, see the layer names in project.godot.
const WALL_MASK: int = (1 << 0) | (1 << 4)


## Empty if the camera is fine, otherwise the reason.
## A ray finds walls between pivot and camera, however thin; the sphere finds a near
## plane that cuts into a wall beside the camera.
static func problem(space: PhysicsDirectSpaceState3D, pivot: Vector3, camera: Vector3, clearance: float) -> String:
	for path: Array in [[pivot, camera], [camera, pivot]]:
		var ray := PhysicsRayQueryParameters3D.create(path[0] as Vector3, path[1] as Vector3, WALL_MASK)
		if not space.intersect_ray(ray).is_empty():
			return "wall between pivot and camera"
	var sphere := SphereShape3D.new()
	sphere.radius = clearance
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform.origin = camera
	query.collision_mask = WALL_MASK
	if not space.intersect_shape(query, 1).is_empty():
		return "near plane inside a wall"
	return ""


## Distance from the camera to the corners of its near plane.
static func near_plane_reach(near: float, fov_deg: float, aspect: float) -> float:
	var half_height: float = tan(deg_to_rad(fov_deg) * 0.5)
	return near * sqrt(1.0 + half_height * half_height * (1.0 + aspect * aspect))
