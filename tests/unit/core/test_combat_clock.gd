extends GutTest

var clock: CombatClock


func before_each() -> void:
	clock = CombatClock.new()
	add_child_autofree(clock)


func test_advance_returns_one_frame_per_tick_at_60_hz() -> void:
	assert_almost_eq(clock.advance(), 1.0 / CombatClock.ticks_per_frame(), 0.0001)


func test_hitstop_freezes_exactly_its_length() -> void:
	clock.add_hitstop(3.0)
	var frozen: int = 0
	while is_zero_approx(clock.advance()):
		frozen += 1
	assert_eq(frozen, int(3.0 * CombatClock.ticks_per_frame()))


func test_overlapping_hitstops_use_the_longest() -> void:
	clock.add_hitstop(6.0)
	clock.add_hitstop(3.0)
	var frozen: int = 0
	while is_zero_approx(clock.advance()):
		frozen += 1
	assert_eq(frozen, int(6.0 * CombatClock.ticks_per_frame()))


func test_strongest_slow_applies_and_clears() -> void:
	clock.set_slow(&"field", 0.75)
	clock.set_slow(&"dodge", 0.6)
	assert_almost_eq(clock.current_scale(), 0.6, 0.0001)
	clock.clear_slow(&"dodge")
	assert_almost_eq(clock.current_scale(), 0.75, 0.0001)


func test_hitstop_wins_over_slow() -> void:
	clock.set_slow(&"field", 0.75)
	clock.add_hitstop(2.0)
	assert_eq(clock.current_scale(), 0.0)


func test_game_speed_option_slows_the_clock_once() -> void:
	Engine.time_scale = 0.5
	var frames: float = clock.advance()
	Engine.time_scale = 1.0
	assert_almost_eq(frames, 0.5 / CombatClock.ticks_per_frame(), 0.0001)


func test_timed_slow_ends_by_itself_and_waits_for_hitstop() -> void:
	var timed := CombatClock.new()
	autofree(timed)
	timed.add_timed_slow(&"dodge", 0.3, 3.0)
	timed.add_hitstop(2.0)
	var passed: Array[float] = []
	for i: int in 7:
		passed.append(snappedf(timed.advance(), 0.01))
	assert_eq(passed, [0.0, 0.0, 0.3, 0.3, 0.3, 1.0, 1.0] as Array[float])
