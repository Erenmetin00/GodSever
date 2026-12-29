extends GutTest
## Without a lock and on the ground the camera must do exactly what the owner approved in Phase 2.
## unlocked_path_phase_2.txt was recorded with the camera code of commit 721357b, before any change of Phase 3.

const RECORDING: String = "res://tests/integration/camera/support/unlocked_path_phase_2.txt"
const COURSE_SCENE: PackedScene = preload("res://scenes/test/camera_course.tscn")
const RIG_SCENE: PackedScene = preload("res://scenes/camera/camera_rig.tscn")
## Metres, degrees and parts of a unit vector. The recording is rounded to six decimals.
const TOLERANCE: float = 0.0001


func test_path_is_the_one_of_phase_2() -> void:
	var course: CameraCourse = COURSE_SCENE.instantiate()
	add_child_autofree(course)
	var target := Node3D.new()
	target.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child_autofree(target)
	var service := TargetingService.new()
	add_child_autofree(service)
	var rig: CameraRig = RIG_SCENE.instantiate()
	rig.target = target
	rig.targeting = service
	# Everything of Phase 3 is wired. It has to stay out of the way.
	rig.air_combat_provider = func() -> bool: return false
	add_child_autofree(rig)
	rig.set_process(false)
	await wait_physics_frames(2)
	var samples: Array[PackedFloat64Array] = UnlockedPath.record(rig, target, course)
	var lines: PackedStringArray = FileAccess.get_file_as_string(RECORDING).strip_edges().split("\n")
	assert_eq(samples.size(), lines.size(), "samples")
	var worst: float = 0.0
	var shortest: float = INF
	for index: int in mini(samples.size(), lines.size()):
		var expected: PackedFloat64Array = lines[index].split_floats(" ")
		for column: int in expected.size():
			worst = maxf(worst, absf(samples[index][column] - expected[column]))
		shortest = minf(shortest, samples[index][7])
	gut.p("compared %d samples, largest difference %.7f" % [samples.size(), worst])
	assert_lt(worst, TOLERANCE)
	assert_lt(shortest, 2.0, "walls really came into the way")
