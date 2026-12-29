extends "res://tests/acceptance/support/camera_course_cases.gd"
## Proves the camera test: a correct rig passes, a rig without collision is caught,
## and the wall probe gives the right answer for boxes with known positions.

var _broken: bool = false


func make_course() -> Node3D:
	var course := Node3D.new()
	var points := Node3D.new()
	points.name = "Points"
	course.add_child(points)
	# Two walls form a corner; the points move away from it until there is free room.
	_add_box(course, Vector3(0.1, 8.0, 60.0), Vector3(-1.0, 4.0, 0.0))
	_add_box(course, Vector3(60.0, 8.0, 0.1), Vector3(0.0, 4.0, -1.0))
	_add_box(course, Vector3(60.0, 1.0, 60.0), Vector3(0.0, -0.5, 0.0))
	for i: int in POINT_COUNT:
		var point := Marker3D.new()
		point.position = Vector3(i * 0.4, 0.0, i * 0.4)
		points.add_child(point)
	return course


func make_rig(course: Node3D) -> Node3D:
	var rig := ReferenceCameraRig.new()
	rig.ignores_walls = _broken
	rig.config = load("res://data/camera/camera_config.tres") as CameraConfig
	rig.target = Node3D.new()
	course.add_child(rig.target)
	course.add_child(rig)
	return rig


func test_rig_without_collision_is_caught() -> void:
	_broken = true
	var course: Node3D = make_course()
	add_child_autofree(course)
	await wait_physics_frames(2)
	var result: Dictionary = await sweep(course, course.get_node(^"Points").get_child(0) as Marker3D)
	_broken = false
	assert_gt((result.problems as Array).size(), 0)


func test_probe_on_known_positions() -> void:
	var world := Node3D.new()
	add_child_autofree(world)
	_add_box(world, Vector3(1.0, 1.0, 1.0), Vector3(100.0, 0.0, 0.0))
	await wait_physics_frames(2)
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var pivot := Vector3(98.0, 0.0, 0.0)
	assert_eq(CameraProbe.problem(space, pivot, Vector3(99.3, 0.0, 0.0), 0.1), "", "20 cm in front")
	assert_ne(CameraProbe.problem(space, pivot, Vector3(99.45, 0.0, 0.0), 0.1), "", "5 cm in front, near plane cuts")
	assert_ne(CameraProbe.problem(space, pivot, Vector3(100.0, 0.0, 0.0), 0.1), "", "inside")
	assert_ne(CameraProbe.problem(space, pivot, Vector3(102.0, 0.0, 0.0), 0.1), "", "behind")
	assert_ne(CameraProbe.problem(space, Vector3(100.0, 0.0, 0.0), Vector3(100.1, 0.0, 0.0), 0.1), "", "both inside")


func _add_box(parent: Node3D, size: Vector3, at: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.position = at
	wall.add_child(shape)
	parent.add_child(wall)
