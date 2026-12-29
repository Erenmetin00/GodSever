extends GutTest
## Combat Design 4, checked from outside at 60 and 120 Hz. Subclasses say which player.
## Expected numbers are written out here on purpose: reading the config would only
## prove that the code uses its own config.

const TOLERANCE: float = 0.02
const TICK_RATES: Array[int] = [60, 120]


## Returns null and fails the test when there is no player to measure.
func make_player() -> CharacterBody3D:
	fail_test("make_player() is not overridden")
	return null


func after_each() -> void:
	await PlayerBench.set_tick_rate(get_tree(), 60)


func test_run_speed(rate: int = use_parameters(TICK_RATES)) -> void:
	var bench: PlayerBench = await make_bench(rate)
	if bench:
		assert_within(await MovementMeasures.run_speed(bench), 6.5, "run speed m/s")


func test_sprint_speed_after_held_dash(rate: int = use_parameters(TICK_RATES)) -> void:
	var bench: PlayerBench = await make_bench(rate)
	if not bench:
		return
	assert_within(await MovementMeasures.sprint_speed(bench), 8.5, "sprint speed m/s")
	assert_true(bench.body.call(&"is_sprinting"), "is_sprinting while dash is held")
	bench.source.dash_held = false
	await bench.run(MotionMath.ticks(30.0))
	assert_false(bench.body.call(&"is_sprinting"), "is_sprinting after release")


func test_full_speed_after_6_frames(rate: int = use_parameters(TICK_RATES)) -> void:
	var bench: PlayerBench = await make_bench(rate)
	if bench:
		assert_within(await MovementMeasures.acceleration_frames(bench, 6.5), 6.0, "frames to full speed")


func test_turn_speed(rate: int = use_parameters(TICK_RATES)) -> void:
	var bench: PlayerBench = await make_bench(rate)
	if bench:
		assert_within(await MovementMeasures.turn_speed(bench), 720.0, "turn speed deg/s")


func test_jump_curve(rate: int = use_parameters(TICK_RATES)) -> void:
	var bench: PlayerBench = await make_bench(rate)
	if not bench:
		return
	var jump: Dictionary = await MovementMeasures.jump(bench)
	if jump.is_empty():
		fail_test("the player did not jump and land")
		return
	assert_within(jump.height, 2.4, "jump height m")
	assert_within(jump.apex_time, 0.36, "time to apex s")
	assert_within(jump.launch, 13.3, "launch speed m/s")
	assert_within(jump.rise_gravity, 37.0, "rise gravity m/s2")
	assert_within(jump.fall_gravity / jump.rise_gravity, 1.25, "fall gravity multiplier")


func test_double_jump(rate: int = use_parameters(TICK_RATES)) -> void:
	var bench: PlayerBench = await make_bench(rate)
	if not bench:
		return
	var jump: Dictionary = await MovementMeasures.double_jump(bench)
	assert_within(jump.height, 1.8, "double jump height m")
	assert_eq(jump.air_jumps, 1, "air jumps per airtime")


func test_ground_dash(rate: int = use_parameters(TICK_RATES)) -> void:
	var bench: PlayerBench = await make_bench(rate)
	if bench:
		var dash: Dictionary = await MovementMeasures.dash(bench, 20.0, false)
		assert_dash(dash, 4.5, 20.0)


func test_air_dash_keeps_its_height(rate: int = use_parameters(TICK_RATES)) -> void:
	var bench: PlayerBench = await make_bench(rate)
	if not bench:
		return
	var dash: Dictionary = await MovementMeasures.dash(bench, 18.0, true)
	assert_dash(dash, 4.0, 18.0)
	assert_lt(dash.drift_y as float, 0.05, "gravity is suspended during the air dash")


func test_one_air_dash_per_airtime(rate: int = use_parameters(TICK_RATES)) -> void:
	var bench: PlayerBench = await make_bench(rate)
	if not bench:
		return
	await MovementMeasures.dash(bench, 18.0, true)
	bench.source.press(InputActions.DASH)
	await bench.run(MotionMath.ticks(40.0))
	assert_eq(bench.count_events(&"dash_started", true), 1, "air dashes in one airtime")
	assert_true(bench.samples[-1].on_floor, "landed again")


## The last accepted press is searched for, because one tick more or less depends on
## how the leaving tick itself is counted. The length must match within that one tick.
func test_coyote_time_is_6_frames(rate: int = use_parameters(TICK_RATES)) -> void:
	await PlayerBench.set_tick_rate(get_tree(), rate)
	var longest: int = 0
	for delay: int in range(MotionMath.ticks(4.0), MotionMath.ticks(8.0) + 1):
		var bench: PlayerBench = await make_bench(rate, Vector3(6.0, 1.0, 6.0))
		if not bench:
			return
		if await MovementMeasures.coyote_jump_works(bench, delay):
			longest = delay
		await discard(bench)
	assert_almost_eq(longest, MotionMath.ticks(6.0), 1, "last tick with a coyote jump")


func test_jump_buffer_is_8_frames(rate: int = use_parameters(TICK_RATES)) -> void:
	var bench: PlayerBench = await make_bench(rate)
	if not bench:
		return
	var landing: int = await MovementMeasures.landing_tick(bench)
	await discard(bench)
	if landing < 0:
		fail_test("the player did not jump and land")
		return
	var longest: int = 0
	for lead: int in range(MotionMath.ticks(6.0), MotionMath.ticks(10.0) + 1):
		bench = await make_bench(rate)
		await MovementMeasures.landing_tick(bench, landing + 1 - lead)
		if bench.event_tick(&"jumped", landing) >= 0:
			longest = lead
		await discard(bench)
	assert_almost_eq(longest, MotionMath.ticks(8.0), 1, "earliest buffered press, ticks before landing")


## Phase 1 plan: frame 10 is the first that allows a jump. Pressed in frame 5, so it is buffered.
func test_jump_leaves_dash_at_frame_10(rate: int = use_parameters(TICK_RATES)) -> void:
	var bench: PlayerBench = await make_bench(rate)
	if not bench:
		return
	bench.source.press(InputActions.DASH)
	await bench.run(MotionMath.ticks(4.0))
	bench.source.press(InputActions.JUMP)
	await bench.run(MotionMath.ticks(12.0))
	var start: int = bench.event_tick(&"dash_started")
	var jump: int = bench.event_tick(&"jumped")
	assert_gt(start, -1, "dash started")
	assert_almost_eq(jump - start, MotionMath.ticks(9.0), 1, "ticks from dash start to jump")


func test_buffered_dash_chains_when_the_dash_ends(rate: int = use_parameters(TICK_RATES)) -> void:
	var bench: PlayerBench = await make_bench(rate)
	if not bench:
		return
	bench.source.press(InputActions.DASH)
	await bench.run(MotionMath.ticks(15.0))
	bench.source.press(InputActions.DASH)
	await bench.run(MotionMath.ticks(20.0))
	var first: int = bench.event_tick(&"dash_started")
	var second: int = bench.event_tick(&"dash_started", first + 1)
	assert_almost_eq(second - first, MotionMath.ticks(20.0), 1, "ticks between two chained dashes")


func test_dash_without_direction_follows_facing(rate: int = use_parameters(TICK_RATES)) -> void:
	var bench: PlayerBench = await make_bench(rate)
	if not bench:
		return
	bench.source.move = Vector2(1.0, 0.0)
	await bench.run(MotionMath.ticks(30.0))
	bench.source.move = Vector2.ZERO
	await bench.run(MotionMath.ticks(30.0))
	var from: Vector3 = bench.samples[-1].position
	bench.source.press(InputActions.DASH)
	await bench.run(MotionMath.ticks(20.0))
	var moved: Vector3 = bench.samples[-1].position - from
	assert_gt(moved.x, 4.0, "dash goes right, where the player was running")
	assert_almost_eq(moved.z, 0.0, 0.1, "no sideways drift")
	assert_gt(bench.samples[-1].forward.x, 0.99, "the body's -Z is the facing")


func make_bench(rate: int, floor_size: Vector3 = Vector3(400.0, 1.0, 400.0)) -> PlayerBench:
	await PlayerBench.set_tick_rate(get_tree(), rate)
	var player: CharacterBody3D = make_player()
	if player == null:
		return null
	var bench := PlayerBench.new()
	add_child_autofree(bench)
	bench.setup(player, floor_size)
	if not await bench.settle():
		fail_test("the player never reached the floor")
		return null
	return bench


## Frees at once, so that the next player does not meet this one.
func discard(bench: PlayerBench) -> void:
	bench.queue_free()
	await get_tree().physics_frame


func assert_dash(dash: Dictionary, metres: float, frames: float) -> void:
	assert_eq(dash.starts, 1, "dash_started emitted once")
	assert_within(dash.distance, metres, "dash distance m")
	# Whether the closing tick still reports a dash frame is up to the implementation.
	assert_almost_eq(dash.frames as float, frames, MotionMath.frames(1.0) + 0.001, "dash length in frames")


func assert_within(measured: float, expected: float, what: String) -> void:
	var off: float = MotionMath.deviation(measured, expected)
	assert_true(off <= TOLERANCE, "%s at %d Hz: measured %.4f, design %.4f, off by %.2f%%" % [
		what, Engine.physics_ticks_per_second, measured, expected, off * 100.0])
