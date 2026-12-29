class_name PlayerInput extends IntentSource
## Reads keyboard, mouse and gamepads. The only place where bindings become presses, see InputBindings.
##
## Events are collected as they arrive and handled in sample(), in order. So nothing between two ticks is lost, not
## even a press and release, and a press takes effect in the first tick after its event.
## Mouse capture is the scene's job.

signal lock_on_pressed
## -1 = left, +1 = right.
signal target_switch_requested(side: int)

## cos 60 degrees: half-angle of the Toward and Back cones, Combat Design 3.
const DIRECTION_CONE_COS: float = 0.5

@export_group("Look")
@export var mouse_sensitivity: float = 0.0025
@export var stick_speed_deg: float = 220.0
## Above 1 the stick is finer near the centre.
@export var stick_curve_exponent: float = 1.8
@export var invert_y: bool = false
@export_group("Sticks")
@export var stick_dead_zone: float = InputBindings.STICK_DEAD_ZONE
## Worn sticks do not reach 1; from here on they count as fully pushed.
@export var stick_outer_zone: float = 0.95

## Returns the camera yaw in radians; wired by the scene.
var view_yaw_provider: Callable
## Callable() -> float: yaw of the picture that the player sees; without it the camera yaw counts.
var screen_yaw_provider: Callable
## Callable() -> Vector3: towards the locked target, or Kael's facing. Without it every press is NEUTRAL.
var reference_direction_provider: Callable
## Callable() -> Vector3: from Kael to the locked target, zero without a lock. Any length; height is ignored.
var lock_direction_provider: Callable
## Callable(move_world: Vector3) -> Vector3: from Kael to the best soft target, zero without one. While the stick means
## Back it gets zero: Back selects an attack and must not make Kael aim at somebody behind him (plan, I-08).
var aim_direction_provider: Callable
## Switch off while the cursor is visible, so that moving it does not turn the camera.
var mouse_look_enabled: bool = true

var _devices: InputDeviceState = InputDeviceState.new()
var _resolver: PressResolver = PressResolver.new()
var _edges: Array[InputEdge] = []
var _look_motion_px: Vector2 = Vector2.ZERO
var _flick_motion_px: Vector2 = Vector2.ZERO
var _stick_flick: StickFlick = StickFlick.new()
var _mouse_flick: MouseFlick = MouseFlick.new()
var _last_device: int = InputDeviceState.KEYBOARD_MOUSE


func _ready() -> void:
	# Accumulated events arrive once per rendered frame, which would blur the order of quick presses.
	Input.use_accumulated_input = false
	InputBindings.install_defaults()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _notification(what: int) -> void:
	match what:
		# While unfocused, paused or outside the tree no release arrives.
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_PAUSED, \
		NOTIFICATION_EXIT_TREE:
			release_all()


## Sees releases even if the interface handles them afterwards.
func _input(event: InputEvent) -> void:
	_note_device(event)
	_edges.append_array(_devices.feed(event, true))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_add_mouse_motion(event)
	else:
		_edges.append_array(_devices.feed(event, false))


## Lets go of everything held. The releases take effect in the next sample().
func release_all() -> void:
	_edges.append_array(_devices.release_all())
	_look_motion_px = Vector2.ZERO
	_flick_motion_px = Vector2.ZERO
	_mouse_flick.reset()


func sample() -> PlayerIntent:
	var frames: float = CombatClock.frames_per_tick()
	# First age, then push: a new press has its full window from this tick on.
	buffer.advance(frames)
	var intent := PlayerIntent.new()
	intent.move = _read_move()
	if view_yaw_provider.is_valid():
		intent.view_yaw = view_yaw_provider.call()
	intent.screen_yaw = screen_yaw_provider.call() if screen_yaw_provider.is_valid() else intent.view_yaw
	if lock_direction_provider.is_valid():
		var towards: Vector3 = lock_direction_provider.call()
		intent.lock_direction = Vector3(towards.x, 0.0, towards.z).normalized()
	var direction: BufferedInput.Direction = _direction_of(intent.move_world())
	if aim_direction_provider.is_valid():
		var wanted: Vector3 = Vector3.ZERO if direction == BufferedInput.Direction.BACK else intent.move_world()
		var aim: Vector3 = aim_direction_provider.call(wanted)
		intent.aim_direction = Vector3(aim.x, 0.0, aim.z).normalized()
	for edge: PressResolver.ActionEdge in _resolver.process(_edges, frames):
		if not edge.pressed:
			buffer.release(edge.action)
		elif edge.action == InputActions.LOCK_ON:
			lock_on_pressed.emit()
		elif edge.action != InputActions.DIVINE_MODIFIER:
			# The modifier only selects a layer; it is never an action of its own.
			buffer.push(edge.action, direction)
	_edges.clear()
	intent.dash_held = _resolver.is_held(InputActions.DASH)
	intent.jump_held = _resolver.is_held(InputActions.JUMP)
	_detect_flicks(frames)
	return intent


## Device index of the gamepad in use, -1 while keyboard and mouse are. For rumble and button prompts.
func active_gamepad() -> int:
	return _last_device


## Presentation asks for vibration here, because only this folder may talk to devices.
func vibrate(device: int, weak: float, strong: float, seconds: float) -> void:
	Input.start_joy_vibration(device, weak, strong, seconds)


## Look motion since the last call in radians: x = yaw to the right, y = pitch up. Polled by the camera every rendered frame.
func consume_look(delta: float) -> Vector2:
	var look: Vector2 = _look_motion_px * mouse_sensitivity
	_look_motion_px = Vector2.ZERO
	var stick: Vector2 = _apply_dead_zone(_read_stick_look())
	if not stick.is_zero_approx():
		var speed: float = pow(stick.length(), stick_curve_exponent) * deg_to_rad(stick_speed_deg)
		look += stick.normalized() * speed * delta
	# Screen and stick y point down.
	return Vector2(look.x, look.y if invert_y else -look.y)


## Only deliberate input counts: presses, and sticks or triggers pushed at least half way. Mouse motion is ignored,
## because a bumped desk must not switch the rumble off.
func _note_device(event: InputEvent) -> void:
	if event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) >= InputBindings.PRESS_THRESHOLD:
			_last_device = event.device
	elif event.is_pressed() and not event.is_echo():
		if event is InputEventJoypadButton:
			_last_device = event.device
		elif event is InputEventKey or event is InputEventMouseButton:
			_last_device = InputDeviceState.KEYBOARD_MOUSE


func _add_mouse_motion(event: InputEventMouseMotion) -> void:
	if not mouse_look_enabled:
		return
	# Unscaled by the window stretch, so sensitivity is the same at every resolution. Synthetic events may lack it.
	var motion: Vector2 = event.screen_relative if event.screen_relative != Vector2.ZERO else event.relative
	_look_motion_px += motion
	_flick_motion_px += motion


func _read_move() -> Vector2:
	var keys: Vector2 = _read_vector(
		InputActions.MOVE_LEFT, InputActions.MOVE_RIGHT, InputActions.MOVE_BACK, InputActions.MOVE_FORWARD,
		InputBindings.DeviceType.KEYBOARD_MOUSE
	).limit_length()
	var stick: Vector2 = _apply_dead_zone(_read_vector(
		InputActions.MOVE_LEFT, InputActions.MOVE_RIGHT, InputActions.MOVE_BACK, InputActions.MOVE_FORWARD,
		InputBindings.DeviceType.GAMEPAD
	))
	return keys if keys.length_squared() >= stick.length_squared() else stick


## y points down, like the stick.
func _read_stick_look() -> Vector2:
	return _read_vector(
		InputActions.LOOK_LEFT, InputActions.LOOK_RIGHT, InputActions.LOOK_UP, InputActions.LOOK_DOWN,
		InputBindings.DeviceType.GAMEPAD
	)


func _read_vector(
	negative_x: StringName, positive_x: StringName, negative_y: StringName, positive_y: StringName,
	device: InputBindings.DeviceType
) -> Vector2:
	return Vector2(
		_strength(positive_x, device) - _strength(negative_x, device),
		_strength(positive_y, device) - _strength(negative_y, device)
	)


func _strength(action: StringName, device: InputBindings.DeviceType) -> float:
	var result: float = 0.0
	for source: String in InputBindings.sources(action, device):
		result = maxf(result, _devices.strength(source))
	return result


## Radial, so diagonals are not favoured, and rescaled, so movement starts at 0 behind the dead zone.
func _apply_dead_zone(stick: Vector2) -> Vector2:
	var length: float = stick.length()
	if length <= stick_dead_zone:
		return Vector2.ZERO
	return stick / length * clampf(inverse_lerp(stick_dead_zone, stick_outer_zone, length), 0.0, 1.0)


func _direction_of(move_world: Vector3) -> BufferedInput.Direction:
	if move_world.is_zero_approx() or not reference_direction_provider.is_valid():
		return BufferedInput.Direction.NEUTRAL
	var reference: Vector3 = reference_direction_provider.call()
	reference.y = 0.0
	if reference.is_zero_approx():
		return BufferedInput.Direction.NEUTRAL
	var alignment: float = move_world.normalized().dot(reference.normalized())
	if alignment >= DIRECTION_CONE_COS - 0.0001:
		return BufferedInput.Direction.TOWARD
	if alignment <= -DIRECTION_CONE_COS + 0.0001:
		return BufferedInput.Direction.BACK
	return BufferedInput.Direction.NEUTRAL


func _detect_flicks(frames: float) -> void:
	var side: int = _stick_flick.update(_read_stick_look(), frames)
	var mouse_side: int = _mouse_flick.update(_flick_motion_px, frames)
	_flick_motion_px = Vector2.ZERO
	if side == 0:
		side = mouse_side
	if side != 0:
		target_switch_requested.emit(side)


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if not connected:
		_edges.append_array(_devices.release_device(device))
		if device == _last_device:
			_last_device = InputDeviceState.KEYBOARD_MOUSE
