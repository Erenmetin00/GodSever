class_name MotionMath extends RefCounted
## Turns sampled positions into the quantities of the design table.
## Verified against analytical trajectories in test_motion_math.gd.


static func seconds_per_tick() -> float:
	return 1.0 / Engine.physics_ticks_per_second


static func ticks(frames: float) -> int:
	return roundi(frames * CombatClock.ticks_per_frame())


static func frames(tick_count: float) -> float:
	return tick_count / CombatClock.ticks_per_frame()


static func horizontal_distance(from: Vector3, to: Vector3) -> float:
	return Vector2(to.x - from.x, to.z - from.z).length()


static func average_speed(samples: Array[MotionSample], first: int, last: int) -> float:
	var travelled: float = horizontal_distance(samples[first].position, samples[last].position)
	return travelled / ((last - first) * seconds_per_tick())


## Acceleration along Y from the mean velocities of the first and last tick in the range.
## For constant acceleration this is exact at every tick rate.
static func vertical_acceleration(heights: PackedFloat64Array) -> float:
	var step: float = seconds_per_tick()
	var last: int = heights.size() - 1
	var first_speed: float = (heights[1] - heights[0]) / step
	var last_speed: float = (heights[last] - heights[last - 1]) / step
	return (last_speed - first_speed) / ((last - 1) * step)


## Speed at the very start of the range, half a tick before the first mean velocity.
static func launch_speed(heights: PackedFloat64Array) -> float:
	var step: float = seconds_per_tick()
	return (heights[1] - heights[0]) / step - vertical_acceleration(heights) * step * 0.5


## Apex time between ticks; counting ticks alone would already cost up to 5% at 60 Hz.
static func time_to_apex(heights: PackedFloat64Array) -> float:
	return launch_speed(heights) / -vertical_acceleration(heights)


static func turned_degrees(samples: Array[MotionSample], first: int, last: int) -> float:
	var total: float = 0.0
	for i: int in range(first + 1, last + 1):
		total += rad_to_deg(samples[i - 1].forward.angle_to(samples[i].forward))
	return total


static func deviation(measured: float, expected: float) -> float:
	return absf(measured - expected) / absf(expected)
