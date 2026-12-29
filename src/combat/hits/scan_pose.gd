class_name ScanPose extends RefCounted
## Geometry of a weapon capsule along a HitPathData. Shared by the scanner and the debug view, so what is drawn
## is what is tested. Pure functions.


## World transform of the capsule: its axis is local Y, its origin the middle of the striking part.
## The round ends lie inside the striking part, so the tip of the path is exactly the reach.
static func capsule(path: HitPathData, frame: float, actor: Transform3D) -> Transform3D:
	return actor * _local_capsule(path, path.grip_at(frame), path.direction_at(frame))


static func _local_capsule(path: HitPathData, grip: Vector3, along: Vector3) -> Transform3D:
	var side: Vector3 = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(side, along, side.cross(along)), grip + along * (path.handle_m + path.length_m) * 0.5)


static func fit(shape: CapsuleShape3D, path: HitPathData) -> void:
	shape.radius = path.radius_m
	shape.height = maxf(path.length_m - path.handle_m, path.radius_m * 2.0)


## Farthest any point of the weapon gets from the actor's origin.
static func outer_radius(path: HitPathData) -> float:
	var farthest: float = 0.0
	for grip: Vector3 in path.grips:
		farthest = maxf(farthest, grip.length())
	return farthest + path.length_m


## Frames at which the capsule is tested to cover `first`..`last`, both included. Between two neighbours no point
## of the weapon moves more than half the capsule's thickness, whatever the length of the tick.
## `travel_m` is the most the actor's own movement displaces a weapon point per frame.
## `poses` receives the capsule at each of these frames in the actor's space.
static func sample_frames(path: HitPathData, first: float, last: float, travel_m: float = 0.0,
		poses: Array[Transform3D] = []) -> PackedFloat64Array:
	var result := PackedFloat64Array([first])
	poses.append(_local_capsule(path, path.grip_at(first), path.direction_at(first)))
	var from: float = first
	# Speed is constant between two keys, so each stretch is divided evenly.
	for key: float in path.frames:
		if key > first and key < last:
			_append_stretch(result, poses, path, from, key, travel_m)
			from = key
	_append_stretch(result, poses, path, from, last, travel_m)
	return result


## Looks the path up only at both ends: that search costs more than the physics query.
static func _append_stretch(result: PackedFloat64Array, poses: Array[Transform3D], path: HitPathData, from: float,
		to: float, travel_m: float) -> void:
	var grip_from: Vector3 = path.grip_at(from)
	var grip_to: Vector3 = path.grip_at(to)
	var along_from: Vector3 = path.direction_at(from)
	var along_to: Vector3 = path.direction_at(to)
	var travel: float = grip_from.distance_to(grip_to) + along_from.angle_to(along_to) * path.length_m
	travel += travel_m * (to - from)
	var steps: int = maxi(ceili(travel / path.radius_m), 1)
	for i: int in range(1, steps + 1):
		var weight: float = float(i) / steps
		result.append(lerpf(from, to, weight))
		poses.append(_local_capsule(path, grip_from.lerp(grip_to, weight), along_from.slerp(along_to, weight).normalized()))
