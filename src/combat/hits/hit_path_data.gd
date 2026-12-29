class_name HitPathData extends Resource
## Pose of a weapon over an action, in the actor's space: -Z forward, +X right, origin at the feet.
## The striking part is a capsule from the grip along `direction`. Hand-authored until clips exist (Phase 3).

## Rising frames; the first key is frame 0. All arrays have the same length.
@export var frames: PackedFloat32Array
@export var grips: PackedVector3Array
## Unit vectors from the grip to the tip.
@export var directions: PackedVector3Array
@export var length_m: float
@export var radius_m: float
## Part of the weapon next to the grip that does not hurt, metres.
@export var handle_m: float = 0.0


func grip_at(frame: float) -> Vector3:
	var span: Vector3 = _span(frame)
	return grips[int(span.x)].lerp(grips[int(span.y)], span.z)


## Turns along the shortest arc, so neighbouring keys must be less than 180 degrees apart.
func direction_at(frame: float) -> Vector3:
	var span: Vector3 = _span(frame)
	return directions[int(span.x)].slerp(directions[int(span.y)], span.z).normalized()


func tip_at(frame: float) -> Vector3:
	return grip_at(frame) + direction_at(frame) * length_m


## (index before, index after, weight)
func _span(frame: float) -> Vector3:
	var last: int = frames.size() - 1
	if frame <= frames[0]:
		return Vector3(0, 0, 0)
	for i: int in range(1, last + 1):
		if frame < frames[i]:
			return Vector3(i - 1, i, inverse_lerp(frames[i - 1], frames[i], frame))
	return Vector3(last, last, 0)
