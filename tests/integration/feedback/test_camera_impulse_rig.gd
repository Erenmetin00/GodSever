extends GutTest
## A kicked rig next to a calm one: afterwards both must show exactly the same picture.

const RIG_SCENE: PackedScene = preload("res://scenes/camera/camera_rig.tscn")
const DELTA: float = 1.0 / 60.0

var target: Node3D
var calm: CameraRig
var kicked: CameraRig


func before_each() -> void:
	target = Node3D.new()
	target.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child_autofree(target)
	calm = _rig()
	kicked = _rig()


func _rig() -> CameraRig:
	var rig: CameraRig = RIG_SCENE.instantiate()
	rig.target = target
	rig.look_provider = func(delta: float) -> Vector2: return Vector2(0.7, 0.2) * delta
	add_child_autofree(rig)
	rig.set_process(false)
	return rig


func _picture(rig: CameraRig) -> Transform3D:
	return (rig.get_node("Camera3D") as Camera3D).global_transform


func test_view_and_place_never_change_and_the_picture_returns_exactly() -> void:
	var largest: float = 0.0
	for frame: int in 120:
		if frame < 60 and frame % 7 == 0:
			kicked.add_kick(Vector2(-1.0, 0.8))
			kicked.add_zoom(0.04, 20.0)
		calm.update_rig(DELTA)
		kicked.update_rig(DELTA)
		largest = maxf(largest, _picture(calm).basis.z.angle_to(_picture(kicked).basis.z))
		assert_eq(kicked.view_yaw(), calm.view_yaw(), "aim")
		assert_eq(kicked.view_forward(), calm.view_forward(), "aim")
		assert_eq(kicked.view_origin(), calm.view_origin(), "place")
		assert_almost_eq(_picture(kicked).basis.x.y, 0.0, 0.0001, "no roll")
	assert_gt(rad_to_deg(largest), 0.8, "the kick was visible")
	assert_eq(_picture(kicked), _picture(calm))
	assert_eq((kicked.get_node("Camera3D") as Camera3D).fov, (calm.get_node("Camera3D") as Camera3D).fov)


func test_positive_kick_looks_up_and_right() -> void:
	kicked.look_provider = Callable()
	kicked.update_rig(DELTA)
	kicked.add_kick(Vector2(1.0, 1.0))
	kicked.update_rig(2.0 * DELTA)
	var forward: Vector3 = -_picture(kicked).basis.z
	assert_gt(forward.y, 0.01)
	assert_gt(forward.x, 0.01)


func test_no_flip_at_the_steepest_view() -> void:
	for pitch: float in [-60.0, 55.0]:
		kicked.set_view(0.5, deg_to_rad(pitch))
		kicked.add_kick(Vector2(signf(pitch) * 2.0, 0.0))
		kicked.update_rig(2.0 * DELTA)
		assert_gt(_picture(kicked).basis.y.y, 0.0)


func test_teleport_ends_the_disturbance() -> void:
	kicked.update_rig(DELTA)
	kicked.add_kick(Vector2(1.0, 0.0))
	kicked.update_rig(DELTA)
	kicked.snap()
	assert_eq((kicked.get_node("Camera3D") as Camera3D).basis, Basis.IDENTITY)
