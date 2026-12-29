class_name InputDeviceState extends RefCounted
## Knows what is physically held on every device and turns events into edges.

## Not a gamepad index: keyboard and first gamepad would both be device 0.
const KEYBOARD_MOUSE: int = -1
## Below the press threshold, so that a trigger trembling around it does not press repeatedly.
const RELEASE_THRESHOLD: float = 0.4
const WHEEL_BUTTONS: Array[MouseButton] = [
	MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT,
]

## Device -> { source: strength 0..1 }; only what is not at rest.
var _strengths: Dictionary[int, Dictionary] = {}
## Device -> { source: true } for everything that counts as pressed.
var _down: Dictionary[int, Dictionary] = {}


## Strongest value of the source on any device.
func strength(source: String) -> float:
	var result: float = 0.0
	for per_source: Dictionary in _strengths.values():
		var value: float = per_source.get(source, 0.0)
		result = maxf(result, value)
	return result


## With `only_decrease` nothing can be pressed, only released. It is used for events the interface may have
## swallowed: a release must arrive even then, or the button would stick.
func feed(event: InputEvent, only_decrease: bool) -> Array[InputEdge]:
	var edges: Array[InputEdge] = []
	if event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event
		_feed_axis(motion, true, only_decrease, edges)
		_feed_axis(motion, false, only_decrease, edges)
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		if not event.is_echo():
			_feed_button(event, only_decrease, edges)
	return edges


## Lets go of everything on one device, as a cancellation.
func release_device(device: int) -> Array[InputEdge]:
	var edges: Array[InputEdge] = []
	for source: String in _down.get(device, {}):
		var edge: InputEdge = InputEdge.create(source, device, false)
		edge.cancelled = true
		edges.append(edge)
	_down.erase(device)
	_strengths.erase(device)
	return edges


func release_all() -> Array[InputEdge]:
	var edges: Array[InputEdge] = []
	for device: int in _strengths.keys():
		edges.append_array(release_device(device))
	return edges


func _feed_button(event: InputEvent, only_decrease: bool, edges: Array[InputEdge]) -> void:
	var device: int = event.device if event is InputEventJoypadButton else KEYBOARD_MOUSE
	var source: String = InputSource.of(event)
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index in WHEEL_BUTTONS:
		# A notch has no duration, and not every platform reports its end.
		if event.is_pressed() and not only_decrease:
			edges.append(InputEdge.create(source, device, true))
			edges.append(InputEdge.create(source, device, false))
		return
	if not event.is_pressed():
		_set_strength(device, source, 0.0, edges)
	elif not only_decrease:
		# Already down means that its release got lost; the new press must still count.
		_set_strength(device, source, 0.0, edges)
		_set_strength(device, source, 1.0, edges)


func _feed_axis(
	motion: InputEventJoypadMotion, positive: bool, only_decrease: bool, edges: Array[InputEdge]
) -> void:
	var source: String = InputSource.axis(motion.axis, positive)
	var value: float = maxf(motion.axis_value if positive else -motion.axis_value, 0.0)
	var current: float = _strengths.get(motion.device, {}).get(source, 0.0)
	if value < current or not only_decrease:
		_set_strength(motion.device, source, minf(value, 1.0), edges)


func _set_strength(device: int, source: String, value: float, edges: Array[InputEdge]) -> void:
	var per_source: Dictionary = _strengths.get_or_add(device, {})
	var down: Dictionary = _down.get_or_add(device, {})
	if value > 0.0:
		per_source[source] = value
	else:
		per_source.erase(source)
	if value >= InputBindings.PRESS_THRESHOLD and not down.has(source):
		down[source] = true
		edges.append(InputEdge.create(source, device, true))
	elif value < RELEASE_THRESHOLD and down.has(source):
		down.erase(source)
		edges.append(InputEdge.create(source, device, false))
