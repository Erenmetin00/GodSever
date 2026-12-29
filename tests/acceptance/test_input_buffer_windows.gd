extends GutTest
## Combat Design 5.1 and 5.2 through the public contract of InputBuffer.

const WINDOWS: Dictionary[StringName, float] = {
	InputActions.LIGHT: 10.0,
	InputActions.HEAVY: 10.0,
	InputActions.DASH: 8.0,
	InputActions.JUMP: 8.0,
	InputActions.GUARD: 6.0,
	InputActions.ESSENCE_1: 10.0,
	InputActions.WEAPON_NEXT: 12.0,
}
## Highest priority first, one action per priority class and family.
const PRIORITY: Array[StringName] = [
	InputActions.SEVER, InputActions.DASH, InputActions.JUMP, InputActions.LIGHT,
]

var buffer: InputBuffer


func before_each() -> void:
	buffer = InputBuffer.new()


func test_windows_at_both_tick_rates() -> void:
	for step: float in [1.0, 0.5]:
		for action: StringName in WINDOWS:
			buffer.clear()
			buffer.push(action)
			var window: float = WINDOWS[action]
			for _i: int in roundi(window / step):
				buffer.advance(step)
			assert_true(buffer.has(action), "%s still stored after %d frames" % [action, window])
			buffer.advance(step)
			assert_false(buffer.has(action), "%s expired after %.1f frames" % [action, window + step])


func test_highest_legal_priority_wins_in_any_order() -> void:
	for reversed: bool in [false, true]:
		buffer.clear()
		var order: Array[StringName] = PRIORITY.duplicate()
		if reversed:
			order.reverse()
		for action: StringName in order:
			buffer.push(action)
		for expected: StringName in PRIORITY:
			var entry: BufferedInput = buffer.consume(PRIORITY)
			assert_eq(entry.action if entry else &"", expected, "reversed=%s" % reversed)


func test_illegal_entries_stay_stored() -> void:
	buffer.push(InputActions.DASH)
	buffer.push(InputActions.JUMP)
	var entry: BufferedInput = buffer.consume([InputActions.JUMP])
	assert_eq(entry.action if entry else &"", InputActions.JUMP)
	assert_true(buffer.has(InputActions.DASH), "the dash was not legal and must survive")
	assert_null(buffer.consume([InputActions.JUMP]), "consumed only once")


func test_one_slot_per_family() -> void:
	buffer.push(InputActions.LIGHT)
	buffer.push(InputActions.HEAVY)
	assert_false(buffer.has(InputActions.LIGHT), "the newer attack replaces the older")
	assert_true(buffer.has(InputActions.HEAVY))


func test_weapon_switch_and_attack_are_both_kept() -> void:
	buffer.push(InputActions.WEAPON_NEXT)
	buffer.push(InputActions.LIGHT)
	assert_true(buffer.has(InputActions.WEAPON_NEXT))
	assert_true(buffer.has(InputActions.LIGHT))


func test_hitstop_does_not_eat_an_input() -> void:
	buffer.push(InputActions.GUARD)
	buffer.extend_windows(12.0)
	for _i: int in 18:
		buffer.advance(1.0)
	assert_true(buffer.has(InputActions.GUARD), "6 frames window + 12 frames hitstop")
	buffer.advance(1.0)
	assert_false(buffer.has(InputActions.GUARD))


func test_release_keeps_the_press() -> void:
	buffer.push(InputActions.HEAVY)
	buffer.release(InputActions.HEAVY)
	var entry: BufferedInput = buffer.consume([InputActions.HEAVY])
	assert_not_null(entry, "a tap must not be lost because the button is up again")
	if entry:
		assert_false(entry.held)
