extends GutTest
## The measuring functions against trajectories whose answers are known on paper.

const TICK_RATES: Array[int] = [60, 120]


func after_each() -> void:
	Engine.physics_ticks_per_second = 60


func test_parabola_gives_its_own_constants(rate: int = use_parameters(TICK_RATES)) -> void:
	Engine.physics_ticks_per_second = rate
	var heights := PackedFloat64Array()
	for i: int in 20:
		var t: float = float(i) / rate
		heights.append(5.0 + 13.3 * t - 0.5 * 37.0 * t * t)
	assert_almost_eq(MotionMath.vertical_acceleration(heights), -37.0, 0.0001)
	assert_almost_eq(MotionMath.launch_speed(heights), 13.3, 0.0001)
	assert_almost_eq(MotionMath.time_to_apex(heights), 13.3 / 37.0, 0.0001)


func test_plain_euler_would_be_noticed() -> void:
	var heights := PackedFloat64Array([0.0])
	var speed: float = 13.3
	for _i: int in 19:
		speed -= 37.0 / 60.0
		heights.append(heights[-1] + speed / 60.0)
	assert_gt(MotionMath.deviation(MotionMath.launch_speed(heights), 13.3), 0.02)


func test_speed_ignores_height(rate: int = use_parameters(TICK_RATES)) -> void:
	Engine.physics_ticks_per_second = rate
	var samples: Array[MotionSample] = []
	for i: int in 31:
		var sample := MotionSample.new()
		sample.position = Vector3(3.0, 7.0 * i, -4.0) * (float(i) / rate)
		samples.append(sample)
	assert_almost_eq(MotionMath.average_speed(samples, 10, 30), 5.0, 0.0001)


func test_turning_adds_up_beyond_half_a_circle() -> void:
	var samples: Array[MotionSample] = []
	for i: int in 25:
		var sample := MotionSample.new()
		sample.forward = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(12.0 * i))
		samples.append(sample)
	assert_almost_eq(MotionMath.turned_degrees(samples, 0, 24), 288.0, 0.01)


func test_frames_and_ticks(rate: int = use_parameters(TICK_RATES)) -> void:
	Engine.physics_ticks_per_second = rate
	assert_eq(MotionMath.ticks(6.0), 6 * rate / 60)
	assert_almost_eq(MotionMath.frames(MotionMath.ticks(20.0)), 20.0, 0.0001)
