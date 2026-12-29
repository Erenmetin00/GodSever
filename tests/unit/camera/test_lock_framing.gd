extends GutTest

const FOV: float = 70.0
const DELTA: float = 1.0 / 60.0

var config: CameraConfig = preload("res://data/camera/camera_config.tres")
var framing: LockFraming


func before_each() -> void:
	framing = LockFraming.new(config)


func _settle(view: Vector2, to_target: Vector3, look: Vector2 = Vector2.ZERO) -> Vector2:
	for frame: int in 240:
		view = framing.advance(view, to_target, look, FOV, DELTA)
	return view


## Angles between the view direction and the target as the camera sees it: x = right, y = up.
func _screen_angles(view: Vector2, to_target: Vector3, distance: float) -> Vector2:
	var basis := Basis.from_euler(Vector3(view.y, view.x, 0.0))
	var local: Vector3 = basis.inverse() * to_target - Vector3(0.0, 0.0, distance)
	return Vector2(atan2(local.x, -local.z), atan2(local.y, -local.z))


func test_turns_to_the_target_in_every_direction() -> void:
	for degrees: int in range(0, 360, 30):
		var to_target: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(degrees)) * 6.0
		var view: Vector2 = _settle(Vector2.ZERO, to_target)
		assert_almost_eq(angle_difference(view.x, deg_to_rad(degrees)), 0.0, 0.001, str(degrees))


func test_target_stays_in_view_at_all_heights_and_with_full_offset() -> void:
	var half := Vector2(TargetScoring.half_view_angle(config), deg_to_rad(FOV) * 0.5)
	var outside: Array[String] = []
	for look: Vector2 in [Vector2.ZERO, Vector2.ONE, -Vector2.ONE, Vector2(1.0, -1.0)]:
		for height: float in [-8.0, -3.0, 0.0, 3.0, 8.0, 15.0]:
			for distance: float in [1.0, 2.0, 5.0, 12.0, 24.0]:
				framing.reset()
				var to_target := Vector3(0.0, height, -distance)
				var view: Vector2 = _settle(Vector2.ZERO, to_target, look)
				for camera: float in [0.4, config.distance_m, config.boss_distance_m]:
					var angles: Vector2 = _screen_angles(view, to_target, camera).abs()
					if angles.x > half.x or angles.y > half.y:
						outside.append("look %s h %s d %s cam %s: %s" % [look, height, distance, camera, angles])
	assert_eq(outside, [] as Array[String])


func test_manual_offset_is_limited_to_20_percent_of_the_view() -> void:
	var to_target := Vector3(0.0, 0.0, -10.0)
	var base: Vector2 = _settle(Vector2.ZERO, to_target)
	var limit := Vector2(TargetScoring.half_view_angle(config) * 2.0, deg_to_rad(FOV)) * 0.2
	for side: float in [-1.0, 1.0]:
		framing.reset()
		var moved: Vector2 = _settle(base, to_target, Vector2(side, 0.0)) - base
		assert_almost_eq(moved.x, side * limit.x, 0.001)
		framing.reset()
		moved = _settle(base, to_target, Vector2(0.0, side)) - base
		assert_almost_eq(moved.y, side * limit.y, 0.001)


func test_same_position_does_not_turn_the_view() -> void:
	var start := Vector2(1.0, -0.2)
	for to_target: Vector3 in [Vector3.ZERO, Vector3.UP * 5.0, Vector3.DOWN * 5.0]:
		framing.reset()
		var view: Vector2 = _settle(start, to_target)
		assert_almost_eq(view.x, start.x, 0.0001, str(to_target))
		assert_true(view.is_finite())


func test_jittering_target_overhead_does_not_shake_the_view() -> void:
	var view := Vector2(0.5, 0.0)
	for frame: int in 240:
		var side: float = 1.0 if frame % 2 == 0 else -1.0
		view = framing.advance(view, Vector3(side * 0.3, 4.0, side * 0.3), Vector2.ZERO, FOV, DELTA)
	assert_almost_eq(view.x, 0.5, 0.0001)


func test_target_passing_overhead_never_turns_faster_than_the_stick() -> void:
	for height: float in [0.5, 3.0, 8.0]:
		var view: Vector2 = _settle(Vector2.ZERO, Vector3(0.05, height, -8.0))
		var largest: float = 0.0
		for frame: int in 300:
			var z: float = minf(-8.0 + 12.0 * frame * DELTA, 8.0)
			var next: Vector2 = framing.advance(view, Vector3(0.05, height, z), Vector2.ZERO, FOV, DELTA)
			largest = maxf(largest, maxf(absf(next.x - view.x), absf(next.y - view.y)))
			view = next
		assert_lte(largest, deg_to_rad(config.stick_speed_deg) * DELTA + 0.0001)
		assert_almost_eq(absf(wrapf(view.x, -PI, PI)), PI, 0.05, "ends up facing the target")


func test_result_does_not_depend_on_the_frame_rate() -> void:
	var results: Array[Vector2] = []
	for fps: int in [30, 60, 240]:
		framing.reset()
		var view := Vector2.ZERO
		@warning_ignore("integer_division")
		for frame: int in fps / 5:
			view = framing.advance(view, Vector3(-3.0, 1.0, -8.0), Vector2.ZERO, FOV, 1.0 / fps)
		results.append(view)
	assert_almost_eq(results[0], results[2], Vector2.ONE * 0.005)
	assert_almost_eq(results[1], results[2], Vector2.ONE * 0.005)
