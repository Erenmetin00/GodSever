extends GutTest
## Single obstacles with known distances.

const RIG_SCENE: PackedScene = preload("res://scenes/camera/camera_rig.tscn")
const DELTA: float = 1.0 / 60.0

var rig: CameraRig
var target: Node3D


func before_each() -> void:
	target = Node3D.new()
	target.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child_autofree(target)
	rig = RIG_SCENE.instantiate()
	rig.target = target
	add_child_autofree(rig)
	rig.set_process(false)


func _block(position: Vector3, shape: Shape3D, layer: int = 1 << 4) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.position = position
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child_autofree(body)
	return body


func _box(size: Vector3) -> BoxShape3D:
	var box := BoxShape3D.new()
	box.size = size
	return box


func _is_near_geometry(position: Vector3, radius: float) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	query.shape = sphere
	query.transform.origin = position
	return not rig.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func test_contracts_in_one_frame_and_returns_slowly() -> void:
	rig.update_rig(DELTA)
	assert_almost_eq(rig.camera_distance(), 4.2, 0.001)
	var wall: StaticBody3D = _block(Vector3(0.0, 2.0, 2.0), _box(Vector3(20.0, 4.0, 0.02)))
	await wait_physics_frames(2)
	rig.update_rig(DELTA)
	assert_lt(rig.camera_distance(), 1.99 - 0.25 + 0.001)
	for frame: int in 60:
		rig.update_rig(DELTA)
	var contracted: float = rig.camera_distance()
	assert_gt(contracted, 1.6)
	wall.collision_layer = 0
	await wait_physics_frames(2)
	rig.update_rig(DELTA)
	assert_almost_eq(rig.camera_distance() - contracted, 6.0 * DELTA, 0.001)
	for frame: int in 60:
		rig.update_rig(DELTA)
	assert_almost_eq(rig.camera_distance(), 4.2, 0.001)


func test_only_layer_5_blocks() -> void:
	_block(Vector3(0.0, 2.0, 2.0), _box(Vector3(20.0, 4.0, 0.2)), 1)
	await wait_physics_frames(2)
	rig.snap()
	assert_almost_eq(rig.camera_distance(), 4.2, 0.001)


func test_pivot_very_close_to_a_wall() -> void:
	_block(Vector3(0.0, 2.0, 0.55), _box(Vector3(20.0, 6.0, 1.0)))
	await wait_physics_frames(2)
	for clearance: float in [0.3, 0.2, 0.1, 0.02]:
		target.position.z = 0.05 - clearance
		for yaw: int in range(0, 360, 15):
			rig.set_view(deg_to_rad(yaw), 0.0)
			rig.snap()
			assert_false(_is_near_geometry(rig.view_origin(), 0.12), "clearance %s yaw %d" % [clearance, yaw])
			assert_lt(rig.view_origin().z, 0.05)


func test_pivot_below_a_ceiling_that_is_too_low() -> void:
	_block(Vector3(0.0, 1.9, 0.0), _box(Vector3(20.0, 1.0, 20.0)))
	await wait_physics_frames(2)
	for pitch: float in [-1.0, 0.0, 0.9]:
		rig.set_view(0.0, pitch)
		rig.snap()
		assert_lt(rig.pivot_position().y, 1.4)
		assert_gt(rig.pivot_position().y, 1.0)
		assert_false(_is_near_geometry(rig.view_origin(), 0.12))


func test_target_inside_geometry_keeps_the_last_free_pivot() -> void:
	_block(Vector3(0.0, 0.0, -20.0), _box(Vector3(30.0, 30.0, 30.0)))
	await wait_physics_frames(2)
	rig.snap()
	target.position.z = -20.0
	rig.update_rig(DELTA)
	assert_false(_is_near_geometry(rig.view_origin(), 0.12))


func test_concave_mesh_blocks_too() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(20.0, 6.0, 0.05)
	_block(Vector3(0.0, 2.0, 2.0), mesh.create_trimesh_shape())
	await wait_physics_frames(2)
	rig.snap()
	assert_lt(rig.camera_distance(), 1.75)


func test_thin_pillar_does_not_make_the_camera_jump() -> void:
	var pillar := CylinderShape3D.new()
	pillar.radius = 0.1
	pillar.height = 6.0
	_block(Vector3(0.0, 2.0, 1.5), pillar)
	await wait_physics_frames(2)
	rig.set_view(-1.0, 0.0)
	rig.snap()
	var hard_step: float = 4.2 - (1.5 - 0.1 - 0.25)
	var largest: float = 0.0
	var previous: float = rig.camera_distance()
	# 90 degrees per second, a usual turn with the stick.
	for frame: int in 80:
		rig.set_view(-1.0 + deg_to_rad(90.0) * DELTA * frame, 0.0)
		rig.update_rig(DELTA)
		largest = maxf(largest, absf(rig.camera_distance() - previous))
		previous = rig.camera_distance()
	gut.p("largest step at the pillar: %.2f m, without anticipation up to %.2f m" % [largest, hard_step])
	assert_lt(largest, hard_step * 0.5)
