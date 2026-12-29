extends GutTest


func _path() -> HitPathData:
	var path := HitPathData.new()
	path.frames = [0.0, 10.0, 12.0]
	path.grips = [Vector3(0, 1, 0), Vector3(0, 1, 0), Vector3(0, 1, -0.5)]
	path.directions = [Vector3.RIGHT, Vector3.RIGHT, Vector3.FORWARD]
	path.length_m = 2.4
	path.radius_m = 0.14
	path.handle_m = 0.4
	return path


func _largest_step(path: HitPathData, frames: PackedFloat64Array) -> float:
	var largest: float = 0.0
	for i: int in range(1, frames.size()):
		largest = maxf(largest, path.tip_at(frames[i]).distance_to(path.tip_at(frames[i - 1])))
		largest = maxf(largest, path.grip_at(frames[i]).distance_to(path.grip_at(frames[i - 1])))
	return largest


func test_capsule_spans_handle_to_tip() -> void:
	var path: HitPathData = _path()
	var shape := CapsuleShape3D.new()
	ScanPose.fit(shape, path)
	var pose: Transform3D = ScanPose.capsule(path, 0.0, Transform3D.IDENTITY)
	assert_almost_eq(pose * Vector3(0, shape.height * 0.5, 0), path.tip_at(0.0), Vector3.ONE * 0.001)
	assert_almost_eq(pose * Vector3(0, -shape.height * 0.5, 0), Vector3(0.4, 1, 0), Vector3.ONE * 0.001)
	assert_almost_eq(pose.basis.determinant(), 1.0, 0.001)


func test_capsule_survives_vertical_blades() -> void:
	var path: HitPathData = _path()
	for direction: Vector3 in [Vector3.UP, Vector3.DOWN]:
		path.directions[0] = direction
		assert_almost_eq(ScanPose.capsule(path, 0.0, Transform3D.IDENTITY).basis.y, direction, Vector3.ONE * 0.001)


func test_no_point_moves_more_than_half_the_thickness() -> void:
	var path: HitPathData = _path()
	for last: float in [10.3, 11.0, 12.0]:
		var frames: PackedFloat64Array = ScanPose.sample_frames(path, 2.0, last)
		assert_eq(frames[0], 2.0)
		assert_almost_eq(frames[-1], last, 0.0001)
		assert_lt(_largest_step(path, frames), path.radius_m + 0.0001)


func test_a_still_blade_needs_few_samples() -> void:
	assert_eq(ScanPose.sample_frames(_path(), 2.0, 9.0).size(), 2)


func test_own_movement_adds_samples() -> void:
	assert_eq(ScanPose.sample_frames(_path(), 2.0, 3.0, 1.4).size(), 11)


func test_sampled_poses_are_the_capsule_of_the_path() -> void:
	var path: HitPathData = _path()
	var poses: Array[Transform3D] = []
	var frames: PackedFloat64Array = ScanPose.sample_frames(path, 8.0, 12.0, 0.0, poses)
	assert_eq(poses.size(), frames.size())
	for i: int in frames.size():
		assert_true(poses[i].is_equal_approx(ScanPose.capsule(path, frames[i], Transform3D.IDENTITY)), "sample %d" % i)
