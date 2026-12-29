extends GutTest
## K-06: in air combat the ground below Kael stays in the picture.

const RIG_SCENE: PackedScene = preload("res://scenes/camera/camera_rig.tscn")

var rig: CameraRig
var camera: Camera3D
var target: Node3D
var is_fighting: bool


func before_each() -> void:
	is_fighting = false
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1 | 1 << 4
	floor_body.position.y = -0.5
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60.0, 1.0, 60.0)
	collision.shape = box
	floor_body.add_child(collision)
	add_child_autofree(floor_body)
	target = Node3D.new()
	target.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child_autofree(target)
	rig = RIG_SCENE.instantiate()
	rig.target = target
	rig.air_combat_provider = func() -> bool: return is_fighting
	add_child_autofree(rig)
	rig.set_process(false)
	camera = rig.get_node("Camera3D")
	await wait_physics_frames(2)
	rig.set_view(0.0, deg_to_rad(-12.0))
	rig.update_rig(1.0 / 60.0)


## Height of the shadow in the picture: 0 = middle, -1 = lower edge.
func _shadow() -> float:
	var local: Vector3 = camera.global_transform.affine_inverse() * Vector3(target.position.x, 0.0, target.position.z)
	return local.y / -local.z / tan(deg_to_rad(camera.fov) * 0.5)


## Up to `height` in 0.3 s, stay there fighting, down again and 2 s on the ground. Returns the shadow at the end of the
## stay. `largest` gets the largest speed, the largest change of speed in one frame, and the time without shadow.
func _fight(height: float, fps: int, largest: Array[float]) -> float:
	var stay: float = 0.0
	var speed: float = 0.0
	for frame: int in roundi(fps * 3.75):
		var time: float = float(frame) / fps
		var share: float = smoothstep(0.0, 0.3, time) - smoothstep(1.5, 1.75, time)
		is_fighting = time > 0.1 and time < 1.5
		target.position.y = height * share
		var before: float = rig.camera_distance()
		rig.update_rig(1.0 / fps)
		var next: float = (rig.camera_distance() - before) * fps
		largest[0] = maxf(largest[0], absf(next))
		largest[1] = maxf(largest[1], absf(next - speed))
		speed = next
		if time < 1.45:
			stay = _shadow()
			largest[2] += 1.0 / fps if stay < -1.0 else 0.0
	return stay


func test_shadow_stays_visible_while_fighting_in_the_air() -> void:
	for height: float in [1.0, 2.4, 3.2, 4.0]:
		for pitch_deg: float in [-25.0, -12.0, 0.0]:
			rig.set_view(0.0, deg_to_rad(pitch_deg))
			var largest: Array[float] = [0.0, 0.0, 0.0]
			var shadow: float = _fight(height, 60, largest)
			gut.p("height %.1f m, pitch %3.0f: shadow at %.2f of the lower half, out of view for %.2f s on the way up" % [
					height, pitch_deg, shadow, largest[2]])
			# A level view from 4 m up reaches the limit of the distance.
			if height < 4.0 or pitch_deg < 0.0:
				assert_lt(largest[2], 0.4)
				assert_gt(shadow, -0.95, "height %s, pitch %s" % [height, pitch_deg])
			assert_almost_eq(rig.camera_distance(), 4.2, 0.02, "back to normal 2 s after landing")


func test_without_it_the_shadow_would_be_gone() -> void:
	rig.air_combat_provider = Callable()
	assert_lt(_fight(3.2, 60, [0.0, 0.0, 0.0]), -1.0)
	assert_almost_eq(rig.camera_distance(), 4.2, 0.0001)


func test_plain_jumps_change_nothing() -> void:
	for frame: int in 60:
		target.position.y = sin(PI * frame / 60.0) * 2.4
		rig.update_rig(1.0 / 60.0)
		assert_almost_eq(rig.camera_distance(), 4.2, 0.0001)


func test_attack_on_the_ground_changes_nothing() -> void:
	is_fighting = true
	for frame: int in 60:
		rig.update_rig(1.0 / 60.0)
	assert_almost_eq(rig.camera_distance(), 4.2, 0.0001)


func test_widens_and_returns_without_popping_at_every_frame_rate() -> void:
	for fps: int in [60, 120, 240]:
		var largest: Array[float] = [0.0, 0.0, 0.0]
		_fight(3.2, fps, largest)
		gut.p("%d fps: up to %.2f m/s, change of speed in one frame up to %.2f m/s" % [fps, largest[0], largest[1]])
		assert_lt(largest[0], 10.0)
		# 1.2 m/s are 2 cm per frame at 60 fps.
		assert_lt(largest[1], 1.2, "no visible jerk")


func test_does_not_pump_between_two_air_attacks() -> void:
	is_fighting = true
	target.position.y = 3.2
	for frame: int in 90:
		rig.update_rig(1.0 / 60.0)
	var wide: float = rig.camera_distance()
	assert_gt(wide, 5.5)
	for frame: int in 60:
		is_fighting = frame % 20 < 10
		target.position.y = 3.2 - 0.5 * absf(sin(frame * 0.2))
		rig.update_rig(1.0 / 60.0)
		assert_almost_eq(rig.camera_distance(), wide, 0.02)


func test_teleport_ends_it() -> void:
	is_fighting = true
	target.position.y = 3.2
	for frame: int in 60:
		rig.update_rig(1.0 / 60.0)
	is_fighting = false
	target.position.y = 0.0
	rig.snap()
	assert_almost_eq(rig.camera_distance(), 4.2, 0.0001)
