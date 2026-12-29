class_name PathCurve extends RefCounted
## Authoring aid: turns a few key poses of a weapon into a smooth HitPathData with one key per frame around the hit.
## Not used by the game.
##
## A key pose is [frame, azimuth, elevation, grip x, grip y, grip z]. Azimuth 0 = forward, +90 = right, 180 = back.
## Elevation above 90 leans the blade backwards over the head, so overhead swings are one continuous angle.
## The curve never overshoots a key pose (monotone cubic): two equal keys give a real standstill.

const CHANNELS: int = 5
## Frames with a key each: from this many before the first active frame until this many after the last.
const DENSE_BEFORE: int = 6
const DENSE_AFTER: int = 8
const SPARSE_STEP: int = 2


static func bake(poses: Array[PackedFloat32Array], action: ActionData, length_m: float, radius_m: float,
		handle_m: float) -> HitPathData:
	var path := HitPathData.new()
	path.length_m = length_m
	path.radius_m = radius_m
	path.handle_m = handle_m
	for frame: int in key_frames(action):
		var value: PackedFloat32Array = sample(poses, frame)
		path.frames.append(frame)
		path.grips.append(_rounded(Vector3(value[2], value[3], value[4])))
		path.directions.append(_rounded(direction(value[0], value[1])))
	return path


## Keeps the files readable. Vector3.snappedf() works in 32 bits and leaves 0.95000005.
static func _rounded(value: Vector3) -> Vector3:
	return Vector3(snappedf(value.x, 0.0001), snappedf(value.y, 0.0001), snappedf(value.z, 0.0001))


static func key_frames(action: ActionData) -> PackedInt32Array:
	var result := PackedInt32Array()
	var frame: int = 0
	while frame < action.total_frames():
		result.append(frame)
		var is_dense: bool = frame >= action.startup_frames - DENSE_BEFORE \
				and frame < action.last_active_frame() + DENSE_AFTER
		frame += 1 if is_dense else SPARSE_STEP
	result.append(action.total_frames())
	return result


static func direction(azimuth_deg: float, elevation_deg: float) -> Vector3:
	var azimuth: float = deg_to_rad(azimuth_deg)
	var elevation: float = deg_to_rad(elevation_deg)
	return Vector3(cos(elevation) * sin(azimuth), sin(elevation), -cos(elevation) * cos(azimuth))


## The five channels at `frame`.
static func sample(poses: Array[PackedFloat32Array], frame: float) -> PackedFloat32Array:
	var i: int = 0
	while i < poses.size() - 2 and frame >= poses[i + 1][0]:
		i += 1
	var width: float = poses[i + 1][0] - poses[i][0]
	var t: float = clampf((frame - poses[i][0]) / width, 0.0, 1.0)
	var result := PackedFloat32Array()
	for channel: int in range(1, CHANNELS + 1):
		var from: float = poses[i][channel]
		var to: float = poses[i + 1][channel]
		result.append(_hermite(from, to, _slope(poses, i, channel) * width, _slope(poses, i + 1, channel) * width, t))
	return result


## Fritsch-Carlson: the weighted harmonic mean of the neighbouring slopes, 0 at turning points and at both ends.
static func _slope(poses: Array[PackedFloat32Array], i: int, channel: int) -> float:
	if i == 0 or i == poses.size() - 1:
		return 0.0
	var width_before: float = poses[i][0] - poses[i - 1][0]
	var width_after: float = poses[i + 1][0] - poses[i][0]
	var before: float = (poses[i][channel] - poses[i - 1][channel]) / width_before
	var after: float = (poses[i + 1][channel] - poses[i][channel]) / width_after
	if before * after <= 0.0:
		return 0.0
	var weight_before: float = 2.0 * width_after + width_before
	var weight_after: float = width_after + 2.0 * width_before
	return (weight_before + weight_after) / (weight_before / before + weight_after / after)


static func _hermite(from: float, to: float, slope_from: float, slope_to: float, t: float) -> float:
	var t2: float = t * t
	var t3: float = t2 * t
	return from * (2.0 * t3 - 3.0 * t2 + 1.0) + slope_from * (t3 - 2.0 * t2 + t) \
			+ to * (3.0 * t2 - 2.0 * t3) + slope_to * (t3 - t2)
