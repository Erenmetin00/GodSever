class_name MovementMeasures extends RefCounted
## One function per value of Combat Design 4. They only measure; tests judge.
## Every function expects a settled bench and leaves it dirty.

const FORWARD := Vector2(0.0, 1.0)


static func run_speed(bench: PlayerBench) -> float:
	bench.source.move = FORWARD
	await bench.run(MotionMath.ticks(90.0))
	return MotionMath.average_speed(bench.samples, MotionMath.ticks(30.0), MotionMath.ticks(90.0) - 1)


static func sprint_speed(bench: PlayerBench) -> float:
	bench.source.move = FORWARD
	bench.source.dash_held = true
	bench.source.press(InputActions.DASH)
	await bench.run(MotionMath.ticks(90.0))
	return MotionMath.average_speed(bench.samples, MotionMath.ticks(45.0), MotionMath.ticks(90.0) - 1)


## Frames until velocity is within 2% of the final speed.
static func acceleration_frames(bench: PlayerBench, full_speed: float) -> float:
	bench.source.move = FORWARD
	await bench.run(MotionMath.ticks(30.0))
	for i: int in bench.samples.size():
		var velocity: Vector3 = bench.samples[i].velocity
		if Vector2(velocity.x, velocity.z).length() >= full_speed * 0.98:
			return MotionMath.frames(i + 1.0)
	return INF


## Degrees per second during the first 10 frames of an almost complete turn.
static func turn_speed(bench: PlayerBench) -> float:
	bench.source.move = FORWARD
	await bench.run(MotionMath.ticks(30.0))
	var first: int = bench.samples.size() - 1
	var last: int = first + MotionMath.ticks(10.0)
	bench.source.view_yaw = deg_to_rad(170.0)
	await bench.run(MotionMath.ticks(12.0))
	return MotionMath.turned_degrees(bench.samples, first, last) / ((last - first) * MotionMath.seconds_per_tick())


## Returns {height, apex_time, launch, rise_gravity, fall_gravity}; empty if the player did not jump.
static func jump(bench: PlayerBench) -> Dictionary:
	await bench.run(1)
	bench.source.press(InputActions.JUMP)
	await bench.run(MotionMath.ticks(60.0))
	var apex: int = _highest(bench, 0)
	var ground: int = _last_grounded_before(bench, apex)
	var landing: int = _first_grounded_after(bench, apex)
	if ground < 0 or landing < 0 or apex - ground < 6 or landing - apex < 6:
		return {}
	# The ticks next to the apex and the landing mix two accelerations and are left out.
	var rise: PackedFloat64Array = bench.heights(ground, apex - 1)
	return {
		height = bench.samples[apex].position.y - bench.samples[ground].position.y,
		apex_time = MotionMath.time_to_apex(rise),
		launch = MotionMath.launch_speed(rise),
		rise_gravity = -MotionMath.vertical_acceleration(rise),
		fall_gravity = -MotionMath.vertical_acceleration(bench.heights(apex + 1, landing - 1)),
	}


## Returns {height, air_jumps}. Jump is pressed again near the first and the second apex.
static func double_jump(bench: PlayerBench) -> Dictionary:
	await bench.run(1)
	bench.source.press(InputActions.JUMP)
	await bench.run(MotionMath.ticks(22.0))
	bench.source.press(InputActions.JUMP)
	var before: float = bench.samples[-1].position.y
	await bench.run(MotionMath.ticks(18.0))
	bench.source.press(InputActions.JUMP)
	await bench.run(MotionMath.ticks(10.0))
	var peak: float = bench.samples[_highest(bench, 0)].position.y
	return {height = peak - before, air_jumps = bench.count_events(&"jumped", true)}


## Returns {distance, frames, drift_y, starts}. `total_frames` is the designed length.
static func dash(bench: PlayerBench, total_frames: float, in_air: bool) -> Dictionary:
	await bench.run(1)
	if in_air:
		bench.source.press(InputActions.JUMP)
		await bench.run(MotionMath.ticks(22.0))
	var before: int = bench.samples.size() - 1
	bench.source.press(InputActions.DASH)
	await bench.run(MotionMath.ticks(total_frames + 5.0))
	var end: int = before + MotionMath.ticks(total_frames)
	var dashing: int = bench.samples.filter(func(s: MotionSample) -> bool: return s.dash_frame > 0).size()
	return {
		distance = MotionMath.horizontal_distance(bench.samples[before].position, bench.samples[end].position),
		frames = MotionMath.frames(dashing),
		drift_y = absf(bench.samples[end].position.y - bench.samples[before].position.y),
		starts = bench.count_events(&"dash_started", in_air),
	}


## True if a jump pressed `delay_ticks` after leaving a ledge still counts as a ground jump.
static func coyote_jump_works(bench: PlayerBench, delay_ticks: int) -> bool:
	bench.source.move = FORWARD
	while bench.samples.is_empty() or bench.samples[-1].on_floor:
		await bench.run(1)
		if bench.samples.size() > MotionMath.ticks(240.0):
			return false
	if delay_ticks > 1:
		await bench.run(delay_ticks - 1)
	bench.source.press(InputActions.JUMP)
	await bench.run(3)
	return bench.count_events(&"jumped", false) == 1


## Tick of the landing after a jump with an early double jump, or -1.
static func landing_tick(bench: PlayerBench, press_tick: int = -1) -> int:
	var second: int = MotionMath.ticks(6.0)
	await bench.run(MotionMath.ticks(100.0), func(tick: int) -> void:
		if tick == 0 or tick == second or tick == press_tick:
			bench.source.press(InputActions.JUMP))
	return _first_grounded_after(bench, _highest(bench, 0))


static func _highest(bench: PlayerBench, first: int) -> int:
	var best: int = first
	for i: int in range(first, bench.samples.size()):
		if bench.samples[i].position.y > bench.samples[best].position.y:
			best = i
	return best


static func _last_grounded_before(bench: PlayerBench, tick: int) -> int:
	for i: int in range(tick, -1, -1):
		if bench.samples[i].on_floor:
			return i
	return -1


static func _first_grounded_after(bench: PlayerBench, tick: int) -> int:
	for i: int in range(tick, bench.samples.size()):
		if bench.samples[i].on_floor:
			return i
	return -1
