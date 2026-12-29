extends GutTest
## Combat Design 5.1 and 5.2.

const A := preload("res://src/core/input_actions.gd")
const WINDOWS: Dictionary[StringName, float] = {
	A.LIGHT: 10.0, A.HEAVY: 10.0, A.WEAPON_ART: 10.0,
	A.DASH: 8.0, A.GUARD: 6.0, A.JUMP: 8.0,
	A.ESSENCE_1: 10.0, A.ESSENCE_2: 10.0, A.ESSENCE_3: 10.0, A.SEVER: 10.0, A.CURSE_RELEASE: 10.0,
	A.WEAPON_NEXT: 12.0, A.WEAPON_1: 12.0, A.WEAPON_2: 12.0, A.WEAPON_3: 12.0,
}
const TICK_RATES: Array[int] = [60, 120, 144]

var buffer: InputBuffer


func before_each() -> void:
	buffer = InputBuffer.new()


## As many whole ticks as fit into the frames; at 144 Hz a window may end between two ticks.
func _advance(frames: float, ticks_per_second: int) -> void:
	for i: int in floori(frames * ticks_per_second / 60.0 + 0.001):
		buffer.advance(60.0 / ticks_per_second)


func _consumed(legal: Array[StringName]) -> StringName:
	var entry: BufferedInput = buffer.consume(legal)
	return entry.action if entry != null else &""


func test_every_window_is_usable_on_its_last_frame_and_gone_one_tick_later() -> void:
	for rate: int in TICK_RATES:
		for action: StringName in WINDOWS:
			buffer = InputBuffer.new()
			buffer.push(action)
			_advance(WINDOWS[action], rate)
			assert_true(buffer.has(action), "%s last frame at %d Hz" % [action, rate])
			buffer.advance(60.0 / rate)
			assert_false(buffer.has(action), "%s one tick later at %d Hz" % [action, rate])
			assert_null(buffer.consume([action]))


func test_extra_window_lengthens_and_is_clamped_to_six() -> void:
	buffer.extra_window_frames = 6.0
	buffer.push(A.GUARD)
	_advance(12.0, 60)
	assert_true(buffer.has(A.GUARD))
	_advance(1.0, 60)
	assert_false(buffer.has(A.GUARD))
	buffer.extra_window_frames = 99.0
	assert_eq(buffer.extra_window_frames, 6.0)
	buffer.extra_window_frames = -1.0
	assert_eq(buffer.extra_window_frames, 0.0)


func test_priority_order_when_everything_is_legal() -> void:
	# Two rounds, because a family holds only one entry.
	for action: StringName in [A.WEAPON_1, A.LIGHT, A.JUMP, A.DASH, A.SEVER] as Array[StringName]:
		buffer.push(action)
	var legal: Array[StringName] = WINDOWS.keys()
	assert_eq(_consumed(legal), A.SEVER)
	assert_eq(_consumed(legal), A.DASH)
	assert_eq(_consumed(legal), A.JUMP)
	assert_eq(_consumed(legal), A.LIGHT)
	assert_eq(_consumed(legal), A.WEAPON_1)
	assert_eq(_consumed(legal), &"")
	for action: StringName in [A.CURSE_RELEASE, A.GUARD, A.WEAPON_ART, A.JUMP] as Array[StringName]:
		buffer.push(action)
	assert_eq(_consumed(legal), A.CURSE_RELEASE)
	assert_eq(_consumed(legal), A.GUARD)
	assert_eq(_consumed(legal), A.JUMP)
	assert_eq(_consumed(legal), A.WEAPON_ART)


func test_essence_is_below_jump_and_above_weapon_art() -> void:
	buffer.push(A.WEAPON_ART)
	buffer.push(A.ESSENCE_2)
	buffer.push(A.JUMP)
	var legal: Array[StringName] = [A.WEAPON_ART, A.ESSENCE_2, A.JUMP]
	assert_eq(_consumed(legal), A.JUMP)
	assert_eq(_consumed(legal), A.ESSENCE_2)
	assert_eq(_consumed(legal), A.WEAPON_ART)


## O-11: Salve shares the slot of Jump, lives as long and gives way to it.
func test_salve_is_a_movement_press_below_jump() -> void:
	assert_true(InputBuffer.is_bufferable(A.SALVE))
	assert_eq(InputBuffer.window_of(A.SALVE), 8.0)
	assert_between(InputBuffer.priority_of(A.SALVE), 31, 39, "below Jump, above the essences")
	buffer.push(A.SALVE)
	buffer.push(A.JUMP)
	assert_false(buffer.has(A.SALVE), "one slot per family")
	buffer.push(A.ESSENCE_1)
	buffer.push(A.SALVE)
	assert_eq(_consumed([A.ESSENCE_1, A.SALVE]), A.SALVE)


func test_priority_table_matches_the_design() -> void:
	var expected: Dictionary[StringName, int] = {
		A.SEVER: 80, A.CURSE_RELEASE: 70, A.DASH: 60, A.GUARD: 50, A.JUMP: 40, A.SALVE: 35,
		A.ESSENCE_1: 30, A.ESSENCE_2: 30, A.ESSENCE_3: 30, A.WEAPON_ART: 25, A.LIGHT: 20, A.HEAVY: 20,
	}
	for action: StringName in expected:
		assert_eq(InputBuffer.priority_of(action), expected[action], action)
	for action: StringName in [A.WEAPON_NEXT, A.WEAPON_1, A.WEAPON_2, A.WEAPON_3] as Array[StringName]:
		assert_lt(InputBuffer.priority_of(action), 20, action)


func test_illegal_higher_priority_entry_is_skipped_and_kept() -> void:
	buffer.push(A.DASH)
	buffer.push(A.LIGHT)
	assert_eq(_consumed([A.LIGHT]), A.LIGHT)
	assert_true(buffer.has(A.DASH))


func test_tie_goes_to_the_newest() -> void:
	buffer.push(A.LIGHT)
	buffer.push(A.HEAVY)
	assert_eq(_consumed([A.LIGHT, A.HEAVY]), A.HEAVY)
	assert_eq(_consumed([A.LIGHT, A.HEAVY]), &"", "one slot per family")


func test_families_do_not_overwrite_each_other() -> void:
	var actions: Array[StringName] = [A.LIGHT, A.DASH, A.JUMP, A.ESSENCE_1, A.WEAPON_2]
	for action: StringName in actions:
		buffer.push(action)
	for action: StringName in actions:
		assert_true(buffer.has(action), action)
	assert_eq(buffer.entries().size(), 5)


func test_same_family_overwrites() -> void:
	var pairs: Array[Array] = [
		[A.LIGHT, A.WEAPON_ART], [A.DASH, A.GUARD], [A.SEVER, A.ESSENCE_3], [A.WEAPON_1, A.WEAPON_NEXT],
	]
	for pair: Array in pairs:
		buffer.clear()
		buffer.push(pair[0])
		buffer.push(pair[1])
		assert_false(buffer.has(pair[0]))
		assert_true(buffer.has(pair[1]))


func test_repress_restarts_the_window() -> void:
	buffer.push(A.JUMP)
	_advance(7.0, 60)
	buffer.push(A.JUMP)
	_advance(8.0, 60)
	assert_true(buffer.has(A.JUMP))


func test_hitstop_extends_stored_windows_by_its_length() -> void:
	for rate: int in TICK_RATES:
		buffer = InputBuffer.new()
		buffer.push(A.GUARD)
		buffer.advance(60.0 / rate)
		buffer.extend_windows(7.0)
		_advance(13.0 - 60.0 / rate, rate)
		assert_true(buffer.has(A.GUARD), "%d Hz" % rate)
		buffer.advance(60.0 / rate)
		assert_false(buffer.has(A.GUARD), "%d Hz" % rate)


func test_press_during_hitstop_gets_the_remaining_hitstop() -> void:
	buffer.extend_windows(12.0)
	_advance(3.0, 60)
	buffer.push(A.GUARD)
	_advance(9.0 + 6.0, 60)
	assert_true(buffer.has(A.GUARD))
	_advance(1.0, 60)
	assert_false(buffer.has(A.GUARD))


func test_hitstop_extension_does_not_outlive_the_hitstop() -> void:
	buffer.extend_windows(3.0)
	_advance(3.0, 60)
	buffer.push(A.GUARD)
	assert_eq(buffer.entries()[0].window_frames, 6.0)


func test_held_frames_count_while_held_and_stop_on_release() -> void:
	buffer.push(A.HEAVY)
	_advance(4.0, 120)
	var entry: BufferedInput = buffer.entries()[0]
	assert_true(entry.held)
	assert_almost_eq(entry.held_frames, 4.0, 0.0001)
	buffer.release(A.HEAVY)
	_advance(2.0, 120)
	assert_false(entry.held)
	assert_almost_eq(entry.held_frames, 4.0, 0.0001)
	assert_almost_eq(entry.age_frames, 6.0, 0.0001)


func test_held_frames_keep_counting_after_consume_and_after_expiry() -> void:
	buffer.push(A.HEAVY)
	var consumed: BufferedInput = buffer.consume([A.HEAVY])
	_advance(30.0, 60)
	assert_almost_eq(consumed.held_frames, 30.0, 0.0001)
	assert_true(buffer.is_held(A.HEAVY))
	assert_almost_eq(buffer.held_frames(A.HEAVY), 30.0, 0.0001)
	buffer.release(A.HEAVY)
	assert_false(consumed.held)
	assert_false(buffer.is_held(A.HEAVY))
	assert_eq(buffer.held_frames(A.HEAVY), 0.0)


func test_clear_drops_presses_but_not_physical_holds_and_reset_drops_both() -> void:
	buffer.push(A.DASH)
	buffer.clear()
	assert_false(buffer.has(A.DASH))
	assert_true(buffer.is_held(A.DASH))
	buffer.reset()
	assert_false(buffer.is_held(A.DASH))


func test_direction_is_stored() -> void:
	buffer.push(A.HEAVY, BufferedInput.Direction.BACK)
	assert_eq(buffer.consume([A.HEAVY]).direction, BufferedInput.Direction.BACK)


func test_actions_without_a_family_are_not_stored() -> void:
	buffer.push(A.LOCK_ON)
	assert_false(InputBuffer.is_bufferable(A.LOCK_ON))
	assert_eq(buffer.entries().size(), 0)
