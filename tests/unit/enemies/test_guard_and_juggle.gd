extends GutTest


func test_guard_breaks_once_and_is_whole_after_its_frames() -> void:
	var guard := GuardValueComponent.new()
	guard.maximum = 70.0
	guard.break_frames = 90.0
	add_child_autofree(guard)
	watch_signals(guard)
	assert_false(guard.take(69.0))
	guard.advance(1000.0)
	assert_eq(guard.current, 1.0, "does not recover by itself")
	assert_true(guard.take(5.0))
	assert_false(guard.take(100.0), "already broken")
	for i: int in 179:
		guard.advance(0.5)
	assert_true(guard.is_broken())
	guard.advance(0.5)
	assert_false(guard.is_broken())
	assert_eq(guard.current, 70.0)
	assert_signal_emit_count(guard, "broken", 1)
	assert_signal_emit_count(guard, "restored", 1)


func test_juggle_weight_ends_at_100() -> void:
	var juggle := JuggleWeight.new()
	for i: int in 3:
		juggle.add(25.0)
	assert_eq(juggle.share(), 0.75)
	assert_false(juggle.is_full())
	juggle.add(26.0)
	assert_true(juggle.is_full())
	assert_eq(juggle.share(), 1.0)
	juggle.clear()
	assert_eq(juggle.share(), 0.0)
