class_name InputTestBase extends GutTest
## Sends real InputEvents through Input and the viewport into a PlayerInput.

const A := preload("res://src/core/input_actions.gd")

var source: PlayerInput
var lock_presses: int
var switches: Array[int]


func before_each() -> void:
	InputBindings.reset()
	lock_presses = 0
	switches = []
	source = PlayerInput.new()
	source.lock_on_pressed.connect(func() -> void: lock_presses += 1)
	source.target_switch_requested.connect(func(side: int) -> void: switches.append(side))
	add_child_autofree(source)


func after_each() -> void:
	Engine.physics_ticks_per_second = 60
	Input.flush_buffered_events()
	InputBindings.reset()


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	_send(event)


func _mouse(index: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = index
	event.pressed = pressed
	_send(event)


func _button(index: JoyButton, pressed: bool, device: int = 0) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = pressed
	event.device = device
	_send(event)


func _axis(axis: JoyAxis, value: float, device: int = 0) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	event.device = device
	_send(event)


func _move_mouse(relative: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = relative
	event.screen_relative = relative
	_send(event)


func _ticks(count: int) -> void:
	for i: int in count:
		source.sample()
