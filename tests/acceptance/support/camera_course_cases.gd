extends GutTest
## Acceptance criterion 3: at every point of the course the camera looks around once at
## three heights, and in no rendered frame may it be inside or behind a wall.

const POINT_COUNT: int = 20
const YAW_STEPS: int = 60
const PITCHES_DEG: Array[float] = [-50.0, 0.0, 40.0]
const ASPECT: float = 16.0 / 9.0

var _look: Vector2 = Vector2.ZERO


func make_course() -> Node3D:
	fail_test("make_course() is not overridden")
	return null


## Rig with config and target set, not yet in the tree. Freed by the caller.
func make_rig(_course: Node3D) -> Node3D:
	fail_test("make_rig() is not overridden")
	return null


func test_camera_stays_out_of_walls_at_20_points() -> void:
	var course: Node3D = make_course()
	if course == null:
		return
	add_child_autofree(course)
	await wait_physics_frames(2)
	var points: Array[Node] = course.find_children("*", "Marker3D", true, false).filter(
		func(node: Node) -> bool: return node.get_parent().name == &"Points")
	assert_eq(points.size(), POINT_COUNT, "points in the course")
	var shortest: float = INF
	var longest: float = 0.0
	for point: Node in points:
		var result: Dictionary = await sweep(course, point as Marker3D)
		assert_eq(result.problems, [], "point %s" % point.name)
		assert_gt(result.turned as float, TAU * 0.9, "the camera really looked around at %s" % point.name)
		shortest = minf(shortest, result.shortest as float)
		longest = maxf(longest, result.longest as float)
	# Without these two, an empty course or a camera glued to the player would pass.
	assert_almost_eq(longest, 4.2, 4.2 * 0.02, "full distance is used where there is room")
	assert_lt(shortest, 4.2 * 0.75, "some walls really push the camera in")


## Looks around at one point. Returns {problems, turned, shortest, longest}.
func sweep(course: Node3D, point: Marker3D) -> Dictionary:
	var rig: Node3D = make_rig(course)
	if rig == null:
		return {problems = ["no rig"], turned = 0.0, shortest = INF, longest = 0.0}
	var target: Node3D = rig.get(&"target")
	var config: CameraConfig = rig.get(&"config")
	target.global_position = point.global_position
	target.reset_physics_interpolation()
	rig.set(&"look_provider", func(_delta: float) -> Vector2: return _look)
	rig.call(&"snap")
	await get_tree().process_frame
	var result: Dictionary = {problems = [], turned = 0.0, shortest = INF, longest = 0.0}
	var pitch: float = 0.0
	for degrees: float in PITCHES_DEG:
		for step: int in YAW_STEPS:
			_look = Vector2(TAU / YAW_STEPS, deg_to_rad(degrees) - pitch)
			pitch = deg_to_rad(degrees)
			var yaw: float = rig.call(&"view_yaw")
			await get_tree().process_frame
			_look = Vector2.ZERO
			result.turned += absf(angle_difference(yaw, rig.call(&"view_yaw") as float)) / PITCHES_DEG.size()
			_judge(rig, target.global_position + Vector3.UP * config.pivot_height_m, result)
	rig.free()
	target.free()
	return result


func _judge(rig: Node3D, pivot: Vector3, result: Dictionary) -> void:
	var cameras: Array[Node] = rig.find_children("*", "Camera3D", true, false)
	if cameras.is_empty():
		result.problems = ["the rig has no Camera3D"]
		return
	var camera := cameras[0] as Camera3D
	var reach: float = CameraProbe.near_plane_reach(camera.near, camera.fov, ASPECT)
	var reason: String = CameraProbe.problem(rig.get_world_3d().direct_space_state, pivot, camera.global_position, reach)
	if reason and result.problems.size() < 3:
		result.problems.append("%s, camera %s" % [reason, camera.global_position])
	var distance: float = pivot.distance_to(camera.global_position)
	result.shortest = minf(result.shortest, distance)
	result.longest = maxf(result.longest, distance)
