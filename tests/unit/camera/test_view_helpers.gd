extends GutTest
## Pure parts of the framing: spring, shoulder, ground distance.

const DELTA: float = 1.0 / 60.0

var config: CameraConfig = preload("res://data/camera/camera_config.tres")


func test_spring_arrives_without_overshoot_at_every_frame_rate() -> void:
	var halfway: Array[float] = []
	for fps: int in [30, 60, 240]:
		var spring := SpringValue.new()
		for frame: int in fps * 4:
			assert_between(spring.advance(1.0, 6.0, 1.0 / fps), 0.0, 1.0)
			if frame == roundi(fps * 0.3) - 1:
				halfway.append(spring.value)
		assert_eq(spring.value, 1.0, "comes to rest exactly")
	assert_almost_eq(halfway[0], halfway[2], 0.0001)
	assert_almost_eq(halfway[1], halfway[2], 0.0001)


func test_spring_starts_gently() -> void:
	var spring := SpringValue.new()
	var first: float = spring.advance(1.0, 6.0, DELTA)
	var second: float = spring.advance(1.0, 6.0, DELTA) - first
	assert_lt(first, second)


func test_shoulder_turn_is_just_enough_and_limited() -> void:
	var shoulder := ShoulderFraming.new(config)
	assert_almost_eq(rad_to_deg(shoulder.goal(4.0, 1.0)), config.shoulder_max_deg, 0.001, "near: the limit")
	assert_eq(shoulder.goal(4.0, 0.0), shoulder.goal(4.0, 1.0), "a target inside Kael is no special case")
	assert_almost_eq(shoulder.goal(4.0, 12.0), 0.0, 0.0001, "far: nothing")
	var turn: float = shoulder.goal(4.0, 5.0)
	assert_between(rad_to_deg(turn), 5.0, config.shoulder_max_deg - 1.0)
	var target := Vector2(sin(turn) * 5.0, 4.0 + cos(turn) * 5.0)
	var touch: float = atan(config.shoulder_body_radius_m / 4.0) + atan(config.shoulder_body_radius_m / 9.0)
	assert_almost_eq(atan2(target.x, target.y), touch, 0.0001, "the outlines just touch")


func test_shoulder_shrinks_steadily_with_the_distance() -> void:
	var shoulder := ShoulderFraming.new(config)
	var last: float = INF
	for step: int in 150:
		var turn: float = shoulder.goal(4.0, step * 0.1)
		assert_lte(turn, last)
		if last < INF:
			assert_lt(rad_to_deg(last - turn), 2.0, "no step at %.1f m" % (step * 0.1))
		last = turn


func test_blocked_side_changes_only_after_a_while() -> void:
	var shoulder := ShoulderFraming.new(config)
	var goal: float = shoulder.goal(4.0, 2.0)
	for frame: int in 29:
		shoulder.advance(shoulder.goal(4.0, 2.0), 0.0, true, DELTA)
	assert_eq(shoulder.goal(4.0, 2.0), goal)
	shoulder.advance(shoulder.goal(4.0, 2.0), 0.0, false, DELTA)
	for frame: int in 29:
		shoulder.advance(shoulder.goal(4.0, 2.0), 0.0, true, DELTA)
	assert_eq(shoulder.goal(4.0, 2.0), goal, "the count starts again")
	shoulder.advance(shoulder.goal(4.0, 2.0), 0.0, true, DELTA)
	assert_eq(shoulder.goal(4.0, 2.0), -goal)


func test_needed_distance_puts_the_ground_at_the_wanted_place() -> void:
	for pitch: float in [-0.6, -0.2, 0.0, 0.3]:
		var distance: float = AerialFraming.needed_distance(4.7, pitch, 70.0, 0.9)
		var view := Basis.from_euler(Vector3(pitch, 0.0, 0.0))
		var local: Vector3 = view.inverse() * (Vector3.DOWN * 4.7 - view.z * distance)
		assert_almost_eq(-local.y / -local.z / tan(deg_to_rad(35.0)), 0.9, 0.0001, str(pitch))
