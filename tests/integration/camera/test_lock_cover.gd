extends GutTest
## K-07: while locked, Kael must not hide the target.

const RIG_SCENE: PackedScene = preload("res://scenes/camera/camera_rig.tscn")
const DELTA: float = 1.0 / 60.0
const POINT_HEIGHT: float = 1.2
const DISTANCES: Array[float] = [1.2, 1.5, 2.0, 3.0, 4.0, 6.0, 10.0]

var rig: CameraRig
var service: TargetingService
var target: Node3D
var point: TargetPoint
var probe: CoverProbe


func before_each() -> void:
	target = Node3D.new()
	target.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child_autofree(target)
	service = TargetingService.new()
	add_child_autofree(service)
	probe = CoverProbe.new()
	add_child_autofree(probe)
	rig = RIG_SCENE.instantiate()
	rig.target = target
	rig.targeting = service
	add_child_autofree(rig)
	rig.set_process(false)
	point = TargetPoint.new()
	add_child_autofree(point)


func _place(foe: Vector3) -> void:
	point.position = foe + Vector3.UP * POINT_HEIGHT
	probe.place(target.position, foe)


## Locks a target straight ahead while the view is off by `view_deg`, and lets the camera settle.
func _lock(distance: float, view_deg: float) -> void:
	_place(Vector3(0.0, 0.0, -distance))
	rig.set_view(deg_to_rad(view_deg), deg_to_rad(-12.0))
	rig.snap()
	service.toggle_lock(target.position, rig.view_origin(), rig.view_forward())
	assert_eq(service.locked_target(), point, "precondition: locked")
	_run(120)


func _run(frames: int) -> void:
	for frame: int in frames:
		rig.update_rig(DELTA)


func _covered(distance: float, view_deg: float) -> float:
	_lock(distance, view_deg)
	var share: float = probe.covered_share(rig.view_origin())
	service.toggle_lock(target.position, rig.view_origin(), rig.view_forward())
	return share


func _shoulder_deg() -> float:
	var picture: float = atan2(-rig.view_forward().x, -rig.view_forward().z)
	return rad_to_deg(angle_difference(rig.view_yaw(), picture))


## As parts of half the picture: 1 = at the edge.
func _on_screen(position: Vector3) -> Vector2:
	var camera: Camera3D = rig.get_node("Camera3D")
	var local: Vector3 = camera.global_transform.affine_inverse() * position
	var half: float = tan(deg_to_rad(camera.fov) * 0.5)
	assert_lt(local.z, 0.0, "in front of the camera")
	return Vector2(local.x / TargetScoring.REFERENCE_ASPECT, local.y) / -local.z / half


func test_probe_knows_full_and_no_cover() -> void:
	# Guards against numbers that are good because the rays hit nothing.
	probe.place(Vector3.ZERO, Vector3(0.0, 0.0, -3.0))
	assert_eq(probe.covered_share(Vector3(0.0, 1.0, 1.0)), 1.0, "straight behind Kael")
	assert_eq(probe.covered_share(Vector3(4.0, 1.0, -3.0)), 0.0, "from the side")


func test_kael_hides_much_less_of_the_target_than_in_phase_2() -> void:
	var now: CameraConfig = rig.config
	var before: CameraConfig = now.duplicate()
	before.shoulder_max_deg = 0.0
	for distance: float in DISTANCES:
		for view_deg: float in [-20.0, 0.0, 20.0]:
			_use(before)
			var old: float = _covered(distance, view_deg)
			_use(now)
			var share: float = _covered(distance, view_deg)
			gut.p("distance %4.1f m, view %3.0f: covered %.2f, before %.2f" % [distance, view_deg, share, old])
			assert_lte(share, 0.4 if distance < 1.5 else 0.25 if distance < 2.0 else 0.1)
			assert_lte(share, old * 0.55)


## The parts of the rig keep the config they were made with, so another one needs another rig.
func _use(config: CameraConfig) -> void:
	rig.free()
	rig = RIG_SCENE.instantiate()
	rig.config = config
	rig.target = target
	rig.targeting = service
	service.config = config
	add_child_autofree(rig)
	rig.set_process(false)


func test_both_stay_well_inside_the_picture() -> void:
	for distance: float in DISTANCES:
		for look: Vector2 in [Vector2.ZERO, Vector2(1.0, 0.0), Vector2(-1.0, 0.0)]:
			_lock(distance, 0.0)
			rig.look_provider = func(delta: float) -> Vector2: return look * 3.0 * delta
			_run(120)
			for position: Vector3 in [target.position + Vector3.UP, point.position]:
				var place: Vector2 = _on_screen(position).abs()
				assert_lt(maxf(place.x, place.y), 0.9, "distance %s, look %s" % [distance, look])
			rig.look_provider = Callable()
			service.toggle_lock(target.position, rig.view_origin(), rig.view_forward())


func test_forward_on_the_stick_still_leads_to_the_target() -> void:
	_lock(3.0, 20.0)
	assert_gt(absf(_shoulder_deg()), 10.0, "the picture is turned")
	assert_almost_eq(rig.view_yaw(), 0.0, 0.001, "the steering is not")


func test_keeps_the_side_of_the_camera() -> void:
	for view_deg: float in [-20.0, 20.0]:
		_lock(3.0, view_deg)
		assert_eq(signf(_shoulder_deg()), signf(view_deg))
		service.toggle_lock(target.position, rig.view_origin(), rig.view_forward())


## The target runs through and around Kael. Neither place nor direction of the camera may jump.
func test_no_jump_and_no_roll_when_the_target_crosses_the_middle() -> void:
	_lock(4.0, 0.0)
	var camera: Camera3D = rig.get_node("Camera3D")
	var side: float = signf(_shoulder_deg())
	var before: Transform3D = camera.global_transform
	var fastest: float = 0.0
	var furthest: float = 0.0
	for frame: int in 600:
		var time: float = frame * DELTA
		_place(Vector3(sin(time * 2.3) * 1.5, 0.0, -cos(time * 1.7) * 4.0))
		rig.update_rig(DELTA)
		fastest = maxf(fastest, rad_to_deg(before.basis.z.angle_to(camera.global_basis.z)))
		furthest = maxf(furthest, before.origin.distance_to(camera.global_position))
		before = camera.global_transform
		assert_almost_eq(camera.global_basis.x.y, 0.0, 0.0001, "roll")
		assert_eq(signf(_shoulder_deg()), side, "the side stays")
	gut.p("fastest turn %.2f degrees, longest way %.3f m per frame" % [fastest, furthest])
	assert_lt(fastest, 5.0)
	assert_lt(furthest, 0.4)


func test_small_steps_across_the_line_do_not_change_the_side() -> void:
	_lock(3.0, 0.0)
	var side: float = signf(_shoulder_deg())
	for frame: int in 600:
		_place(Vector3(sin(frame * 0.8) * 0.8, 0.0, -3.0))
		rig.look_provider = func(delta: float) -> Vector2: return Vector2(sin(frame * 0.5), 0.0) * delta
		rig.update_rig(DELTA)
		assert_eq(signf(_shoulder_deg()), side)


func test_player_can_push_the_camera_to_the_other_side() -> void:
	_lock(3.0, 20.0)
	assert_gt(_shoulder_deg(), 10.0)
	# Looking right turns the view clockwise and brings the camera to Kael's left.
	rig.look_provider = func(delta: float) -> Vector2: return Vector2(3.0, 0.0) * delta
	_run(60)
	assert_lt(_shoulder_deg(), -10.0)
	rig.look_provider = Callable()
	_run(120)
	assert_lt(_shoulder_deg(), -10.0, "and it stays there")


func test_a_wall_at_one_side_sends_the_camera_to_the_other() -> void:
	_wall(0.9)
	await wait_physics_frames(2)
	_lock(2.0, 5.0)
	assert_lt(_shoulder_deg(), -10.0, "away from the wall")
	assert_almost_eq(rig.camera_distance(), 4.2, 0.05)
	assert_lt(probe.covered_share(rig.view_origin()), 0.15)


## Two metres wide: a full turn around Kael would push the camera to less than half its distance.
func test_a_corridor_costs_almost_no_distance_compared_with_phase_2() -> void:
	_wall(1.1)
	_wall(-1.1)
	await wait_physics_frames(2)
	var now: CameraConfig = rig.config
	var before: CameraConfig = now.duplicate()
	before.shoulder_max_deg = 0.0
	_use(before)
	_lock(2.0, 0.0)
	var old: float = rig.camera_distance()
	service.toggle_lock(target.position, rig.view_origin(), rig.view_forward())
	_use(now)
	_lock(2.0, 0.0)
	gut.p("corridor: distance %.2f m, before %.2f m, turned %.1f degrees" % [rig.camera_distance(), old, _shoulder_deg()])
	assert_gt(rig.camera_distance(), old * 0.9)


func _wall(x: float) -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = 1 << 4
	wall.position = Vector3(x, 2.0, 0.0)
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.2, 4.0, 20.0)
	collision.shape = box
	wall.add_child(collision)
	add_child_autofree(wall)


func test_picture_stands_still_after_unlocking() -> void:
	_lock(2.0, 0.0)
	service.toggle_lock(target.position, rig.view_origin(), rig.view_forward())
	assert_null(service.locked_target())
	var eye: Vector3 = rig.view_origin()
	var forward: Vector3 = rig.view_forward()
	var steering: float = rig.view_yaw()
	for frame: int in 120:
		rig.update_rig(DELTA)
		assert_almost_eq(rig.view_origin(), eye, Vector3.ONE * 0.001)
		assert_almost_eq(rig.view_forward(), forward, Vector3.ONE * 0.001)
		assert_lt(absf(rad_to_deg(rig.view_yaw() - steering)), 3.0, "the steering follows gently")
		steering = rig.view_yaw()
	assert_almost_eq(_shoulder_deg(), 0.0, 0.01)
