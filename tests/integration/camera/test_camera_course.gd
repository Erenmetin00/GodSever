extends GutTest
## Acceptance: the camera is never inside or behind geometry in the 20-point course.

const COURSE_SCENE: PackedScene = preload("res://scenes/test/camera_course.tscn")
const RIG_SCENE: PackedScene = preload("res://scenes/camera/camera_rig.tscn")
const DELTA: float = 1.0 / 60.0
const YAW_STEP_DEG: int = 5
const WALK_SPEED: float = 8.5
const ASPECT: float = 16.0 / 9.0

var course: CameraCourse
var rig: CameraRig
var camera: Camera3D
var target: Node3D
var service: TargetingService
var checked: int = 0


func before_each() -> void:
	checked = 0
	course = COURSE_SCENE.instantiate()
	add_child_autofree(course)
	target = Node3D.new()
	target.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child_autofree(target)
	service = TargetingService.new()
	add_child_autofree(service)
	rig = RIG_SCENE.instantiate()
	rig.target = target
	rig.targeting = service
	add_child_autofree(rig)
	rig.set_process(false)
	# Worst case: the near plane is largest at the widest field of view.
	rig.set_fov(90.0)
	camera = rig.get_node("Camera3D")
	await wait_physics_frames(2)


func _pitches() -> Array[float]:
	return [deg_to_rad(rig.config.min_pitch_deg), 0.0, deg_to_rad(rig.config.max_pitch_deg)]


func _is_inside(position: Vector3) -> bool:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = position
	query.collision_mask = CameraCourse.GEOMETRY_LAYERS
	return not course.get_world_3d().direct_space_state.intersect_point(query, 1).is_empty()


func _is_blocked(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, CameraCourse.GEOMETRY_LAYERS)
	query.hit_from_inside = true
	return not course.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _near_corners() -> Array[Vector3]:
	var corners: Array[Vector3] = []
	var height: float = camera.near * tan(deg_to_rad(camera.fov) * 0.5)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			corners.append(camera.global_transform * Vector3(x * height * ASPECT, y * height, -camera.near))
	return corners


## Appends every broken rule for the current frame. `pivot` is where the view has to start.
func _check(pivot: Vector3, label: String, violations: Array[String]) -> void:
	checked += 1
	var eye: Vector3 = camera.global_position
	if _is_inside(eye):
		violations.append(label + ": camera inside")
	if _is_blocked(pivot, eye):
		violations.append(label + ": pivot hidden")
	for corner: Vector3 in _near_corners():
		if _is_inside(corner) or _is_blocked(eye, corner):
			violations.append(label + ": near plane clips")


func test_course_has_20_named_points_on_solid_ground() -> void:
	assert_eq(course.points().size(), 20)
	for index: int in 20:
		var point: Marker3D = course.points()[index]
		assert_eq(point.name, CameraCourse.POINT_NAMES[index])
		var feet: Vector3 = point.global_position
		assert_false(_is_inside(feet + Vector3.UP * 1.5), point.name + ": pivot must be free")
		assert_true(_is_blocked(feet + Vector3.UP * 0.5, feet + Vector3.DOWN * 0.1), point.name + ": ground")


func test_checks_detect_a_camera_in_a_wall() -> void:
	# Guards against a test that passes because its queries find nothing.
	var wall: Vector3 = course.get_node("Points/wall_behind").global_position + Vector3(0.0, 1.5, 0.75)
	rig.global_position = wall
	camera.position = Vector3.ZERO
	var violations: Array[String] = []
	_check(wall + Vector3.FORWARD, "probe", violations)
	assert_eq(violations.size(), 6)


func test_sweep_with_snap_at_every_point() -> void:
	for point: Marker3D in course.points():
		var violations: Array[String] = []
		target.global_position = point.global_position
		for pitch: float in _pitches():
			for yaw: int in range(0, 360, YAW_STEP_DEG):
				rig.set_view(deg_to_rad(yaw), pitch)
				rig.snap()
				_check(point.global_position + Vector3.UP * 1.5, "%s yaw %d pitch %.2f" % [point.name, yaw, pitch], violations)
		assert_eq(violations, [] as Array[String], point.name)
	gut.p("snap positions checked: %d" % checked)
	assert_eq(checked, 20 * 3 * 72)


func test_continuous_sweep_at_every_point() -> void:
	for point: Marker3D in course.points():
		var violations: Array[String] = []
		target.global_position = point.global_position
		for pitch: float in _pitches():
			for yaw: int in range(0, 720, YAW_STEP_DEG):
				rig.set_view(deg_to_rad(yaw), pitch)
				rig.update_rig(DELTA)
				_check(point.global_position + Vector3.UP * 1.5, "%s yaw %d pitch %.2f" % [point.name, yaw, pitch], violations)
		assert_eq(violations, [] as Array[String], point.name)
	gut.p("continuous positions checked: %d" % checked)


## The straight way leads through walls, which is harsher than anything a player can do.
func test_moving_between_points_while_turning() -> void:
	var violations: Array[String] = []
	var points: Array[Marker3D] = course.points()
	for pitch: float in _pitches():
		target.global_position = points[0].global_position
		rig.set_view(0.0, pitch)
		rig.snap()
		for index: int in points.size():
			var goal: Vector3 = points[(index + 1) % points.size()].global_position
			while not target.global_position.is_equal_approx(goal):
				target.global_position = target.global_position.move_toward(goal, WALK_SPEED * DELTA)
				rig.set_view(rig.view_yaw() + 0.05, pitch)
				rig.update_rig(DELTA)
				_check(rig.pivot_position(), "to %s at %s" % [points[(index + 1) % points.size()].name, target.global_position], violations)
	gut.p("moving positions checked: %d" % checked)
	assert_gt(checked, 3000)
	assert_eq(violations.size(), 0, "\n".join(violations.slice(0, 20)))


func test_locked_boss_at_every_point() -> void:
	var violations: Array[String] = []
	for point: Marker3D in course.points():
		target.global_position = point.global_position
		for degrees: int in range(0, 360, 45):
			var boss := TargetPoint.new()
			boss.is_boss = true
			add_child(boss)
			boss.global_position = point.global_position + Vector3(0.0, 1.5, -0.3).rotated(Vector3.UP, deg_to_rad(degrees))
			rig.set_view(deg_to_rad(degrees), 0.0)
			rig.snap()
			service.toggle_lock(point.global_position, boss.global_position, rig.view_forward())
			assert_eq(service.locked_target(), boss, "precondition: locked")
			for frame: int in 30:
				boss.global_position += Vector3(0.0, 0.1, -0.2).rotated(Vector3.UP, deg_to_rad(degrees))
				rig.update_rig(DELTA)
				_check(point.global_position + Vector3.UP * 1.5, "%s boss %d" % [point.name, degrees], violations)
			service.unregister(boss)
			service.toggle_lock(point.global_position, Vector3.ZERO, Vector3.ZERO)
			if service.locked_target() != null:
				service.toggle_lock(point.global_position, Vector3.ZERO, Vector3.ZERO)
			boss.free()
	gut.p("locked positions checked: %d" % checked)
	assert_eq(violations.size(), 0, "\n".join(violations.slice(0, 20)))


## Locked target beside every point, near enough for the full turn around Kael, on both sides.
func test_shoulder_at_every_point() -> void:
	var violations: Array[String] = []
	for point: Marker3D in course.points():
		target.global_position = point.global_position
		for degrees: int in range(0, 360, 45):
			for side: float in [-0.2, 0.2]:
				var foe := TargetPoint.new()
				add_child(foe)
				foe.global_position = point.global_position + Vector3(0.0, 1.2, -1.5).rotated(Vector3.UP, deg_to_rad(degrees))
				rig.set_view(deg_to_rad(degrees) + side, -0.2)
				rig.snap()
				service.toggle_lock(point.global_position, rig.view_origin(), rig.view_forward())
				for frame: int in 45:
					rig.update_rig(DELTA)
					_check(point.global_position + Vector3.UP * 1.5, "%s shoulder %d" % [point.name, degrees], violations)
				foe.free()
				rig.update_rig(DELTA)
	gut.p("shoulder positions checked: %d" % checked)
	assert_eq(violations.size(), 0, "\n".join(violations.slice(0, 20)))


## The shot leaves the pivot, so the view has to be free from the place it looks at.
func test_framed_shot_at_every_point() -> void:
	var violations: Array[String] = []
	var shots: int = 0
	for point: Marker3D in course.points():
		target.global_position = point.global_position
		for degrees: int in range(0, 360, 45):
			var victim := Node3D.new()
			victim.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(victim)
			victim.global_position = point.global_position + Vector3(0.0, 0.0, -2.0).rotated(Vector3.UP, deg_to_rad(degrees))
			rig.set_view(deg_to_rad(degrees), -0.2)
			rig.snap()
			rig.shot.start(target, victim)
			for frame: int in 70:
				if frame == 40:
					rig.shot.stop()
				rig.update_rig(DELTA)
				_check(rig.pivot_position(), "%s shot %d frame %d" % [point.name, degrees, frame], violations)
				if frame == 0:
					shots += int(rig.shot.is_running())
			victim.free()
	gut.p("framed positions checked: %d, places with room for a shot: %d of 160" % [checked, shots])
	assert_gt(shots, 80, "most places have room")
	assert_eq(violations.size(), 0, "\n".join(violations.slice(0, 20)))
