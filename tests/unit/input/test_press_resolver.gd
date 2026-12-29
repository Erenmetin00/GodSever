extends GutTest
## Divine layer and the L3 + R3 chord, on synthetic edges.

const A := preload("res://src/core/input_actions.gd")
const LT := "joy_axis:4:+"
const X := "joy_button:2"
const FACE: Dictionary[String, Array] = {
	"joy_button:2": [A.LIGHT, A.ESSENCE_1],
	"joy_button:3": [A.HEAVY, A.ESSENCE_2],
	"joy_button:1": [A.DASH, A.ESSENCE_3],
	"joy_button:0": [A.JUMP, A.SEVER],
}
const L3 := "joy_button:7"
const R3 := "joy_button:8"

var resolver: PressResolver


func before_each() -> void:
	InputBindings.reset()
	resolver = PressResolver.new()


func after_all() -> void:
	InputBindings.reset()


## "+source" presses, "-source" releases. Returns "+action" and "-action".
func _tick(edges: Array[String] = [], frames: float = 1.0) -> Array[String]:
	var typed: Array[InputEdge] = []
	for text: String in edges:
		typed.append(InputEdge.create(text.substr(1), 0, text.begins_with("+")))
	var result: Array[String] = []
	for edge: PressResolver.ActionEdge in resolver.process(typed, frames):
		result.append(("+" if edge.pressed else "-") + edge.action)
	return result


func test_face_buttons_without_modifier() -> void:
	for source: String in FACE:
		assert_eq(_tick(["+" + source]), ["+" + FACE[source][0]] as Array[String])
		assert_eq(_tick(["-" + source]), ["-" + FACE[source][0]] as Array[String])


func test_face_buttons_with_modifier_give_only_the_divine_action() -> void:
	_tick(["+" + LT])
	for source: String in FACE:
		assert_eq(_tick(["+" + source]), ["+" + FACE[source][1]] as Array[String])
		assert_eq(_tick(["-" + source]), ["-" + FACE[source][1]] as Array[String])


func test_other_buttons_still_work_with_modifier() -> void:
	_tick(["+" + LT])
	assert_eq(_tick(["+joy_button:9"]), ["+guard"] as Array[String])


func test_modifier_in_the_same_tick_counts_in_either_order() -> void:
	assert_eq(_tick(["+" + X, "+" + LT]).filter(_is_attack_or_essence), ["+essence_1"])
	resolver = PressResolver.new()
	assert_eq(_tick(["+" + LT, "+" + X]).filter(_is_attack_or_essence), ["+essence_1"])


func _is_attack_or_essence(text: String) -> bool:
	return "light" in text or "essence" in text


func test_release_belongs_to_the_action_that_was_pressed() -> void:
	_tick(["+" + LT])
	_tick(["+" + X])
	_tick(["-" + LT])
	assert_eq(_tick(["-" + X]), ["-essence_1"] as Array[String])
	_tick(["+" + X])
	_tick(["+" + LT])
	assert_eq(_tick(["-" + X]), ["-light"] as Array[String])


func test_direct_essence_works_without_modifier() -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_PADDLE1
	InputBindings.rebind(A.ESSENCE_1, event, false, true)
	assert_eq(_tick(["+joy_button:%d" % JOY_BUTTON_PADDLE1]), ["+essence_1"] as Array[String])


func test_chord_in_either_order_never_locks_on() -> void:
	for order: Array in [[L3, R3], [R3, L3]] as Array[Array]:
		resolver = PressResolver.new()
		var seen: Array[String] = _tick(["+" + order[0]])
		for i: int in 5:
			seen.append_array(_tick())
		seen.append_array(_tick(["+" + order[1]]))
		for i: int in 20:
			seen.append_array(_tick())
		assert_eq(seen, ["+curse_release"] as Array[String])
		seen = _tick(["-" + order[0]])
		seen.append_array(_tick(["-" + order[1]]))
		assert_eq(seen, ["-curse_release"] as Array[String])


func test_quick_r3_tap_locks_on_at_release() -> void:
	assert_eq(_tick(["+" + R3]), [] as Array[String])
	assert_eq(_tick(["-" + R3]), ["+lock_on", "-lock_on"] as Array[String])
	assert_eq(_tick(["+" + R3, "-" + R3]), ["+lock_on", "-lock_on"] as Array[String])


func test_held_r3_locks_on_after_the_chord_window() -> void:
	for frames: float in [1.0, 0.5] as Array[float]:
		resolver = PressResolver.new()
		_tick(["+" + R3], frames)
		for i: int in int(6.0 / frames) - 1:
			assert_eq(_tick([], frames), [] as Array[String])
		assert_eq(_tick([], frames), ["+lock_on"] as Array[String])
		assert_eq(_tick(["+" + L3], frames), [] as Array[String], "too late for the chord")


func test_resting_on_l3_does_not_turn_lock_on_into_curse_release() -> void:
	_tick(["+" + L3])
	for i: int in 30:
		_tick()
	assert_eq(_tick(["+" + R3]), ["+lock_on"] as Array[String])


func test_single_button_curse_release() -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_BACK
	InputBindings.rebind(A.CURSE_RELEASE, event)
	assert_eq(_tick(["+joy_button:%d" % JOY_BUTTON_BACK]), ["+curse_release"] as Array[String])
	assert_eq(_tick(["+" + R3]), ["+lock_on"] as Array[String], "no chord, no delay")


func test_two_sources_release_only_with_the_last() -> void:
	_tick(["+key:%d" % KEY_SHIFT])
	_tick(["+joy_button:1"])
	assert_eq(_tick(["-key:%d" % KEY_SHIFT]), [] as Array[String])
	assert_true(resolver.is_held(A.DASH))
	assert_eq(_tick(["-joy_button:1"]), ["-dash"] as Array[String])
	assert_false(resolver.is_held(A.DASH))


func test_cancelled_release_does_not_fire_a_waiting_lock_on() -> void:
	_tick(["+" + R3])
	var edge: InputEdge = InputEdge.create(R3, 0, false)
	edge.cancelled = true
	assert_eq(resolver.process([edge], 1.0).size(), 0)
	assert_eq(_tick([], 10.0), [] as Array[String])
