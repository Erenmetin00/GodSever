class_name ReferencePlayer extends CharacterBody3D
## Smallest player that meets Combat Design 4. It exists only to prove that the
## acceptance tests can pass, and that they fail when `error_scale` spoils a value.
## Never use it as a model for the real player, and never tune it to match one.

signal jumped(is_air_jump: bool)
signal landed
signal dash_started(is_air_dash: bool)
signal dash_ended

const RUN: float = 6.5
const SPRINT: float = 8.5
const RISE: float = 37.0
const LAUNCH: float = 13.3
const FALL: float = 37.0 * 1.25
const DOUBLE_JUMP_HEIGHT: float = 1.8

var intent_source: IntentSource
## Multiplies every speed and gravity; anything but 1 is a deliberate defect.
var error_scale: float = 1.0
## Extra coyote frames; anything but 0 is a deliberate defect.
var coyote_error: float = 0.0

var _speed: float = 0.0
var _rise_speed: float = 0.0
var _air_frames: float = 0.0
var _jumped: bool = false
var _air_jumps: int = 0
var _air_dashes: int = 0
var _sprinting: bool = false
var _dash_elapsed: float = -1.0
var _dash_total: float = 0.0
var _dash_direction: Vector3


func _init() -> void:
	collision_layer = 2
	collision_mask = 1
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)
	var visual := Node3D.new()
	visual.name = "Visual"
	add_child(visual)


func current_state() -> StringName:
	if _dash_elapsed >= 0.0:
		return &"dash"
	return &"grounded" if is_on_floor() else &"airborne"


func dash_frame() -> int:
	return 0 if _dash_elapsed < 0.0 else ceili(_dash_elapsed - 0.001)


func is_sprinting() -> bool:
	return _sprinting


func _physics_process(delta: float) -> void:
	var intent: PlayerIntent = intent_source.sample()
	var step: float = 1.0 / CombatClock.ticks_per_frame()
	_end_finished_dash(intent)
	_start_dash(intent)
	_start_jump()
	if _dash_elapsed >= 0.0:
		_dash_elapsed += step
		var metres: float = 4.5 if _dash_total == 20.0 else 4.0
		velocity = _dash_direction * metres / (_dash_total / 60.0) * error_scale
		move_and_slide()
		return
	_walk(intent, step)
	_move_vertically(delta, step)


func _end_finished_dash(intent: PlayerIntent) -> void:
	if _dash_elapsed >= _dash_total - 0.001 and _dash_elapsed >= 0.0:
		_dash_elapsed = -1.0
		_rise_speed = 0.0
		_sprinting = intent.dash_held and is_on_floor()
		dash_ended.emit()


func _start_dash(intent: PlayerIntent) -> void:
	var grounded: bool = is_on_floor()
	if _dash_elapsed >= 0.0 or (not grounded and _air_dashes >= 1):
		return
	if intent_source.buffer.consume([InputActions.DASH]) == null:
		return
	_air_dashes += 0 if grounded else 1
	var wish: Vector3 = intent.move_world()
	_dash_direction = -global_basis.z if wish.is_zero_approx() else wish.normalized()
	_dash_total = 20.0 if grounded else 18.0
	_dash_elapsed = 0.0
	dash_started.emit(not grounded)


func _start_jump() -> void:
	if _dash_elapsed >= 0.0 and (_dash_elapsed < 9.0 - 0.001 or not is_on_floor()):
		return
	var from_ground: bool = not _jumped and _air_frames < 6.0 + coyote_error + 0.001
	if not from_ground and _air_jumps >= 1:
		return
	if intent_source.buffer.consume([InputActions.JUMP]) == null:
		return
	_dash_elapsed = -1.0
	_rise_speed = (LAUNCH if from_ground else sqrt(2.0 * RISE * DOUBLE_JUMP_HEIGHT)) * error_scale
	_air_jumps += 0 if from_ground else 1
	_jumped = true
	jumped.emit(not from_ground)


func _walk(intent: PlayerIntent, step: float) -> void:
	var wish: Vector3 = intent.move_world()
	_sprinting = _sprinting and intent.dash_held and not wish.is_zero_approx()
	var goal: float = (SPRINT if _sprinting else RUN) * wish.length() * error_scale
	_speed = move_toward(_speed, goal, RUN / 6.0 * step)
	if not wish.is_zero_approx():
		var target: float = atan2(-wish.x, -wish.z)
		rotation.y = rotate_toward(rotation.y, target, deg_to_rad(12.0) * step * error_scale)
	var direction: Vector3 = wish.normalized() if not wish.is_zero_approx() else -global_basis.z
	velocity = direction * _speed


func _move_vertically(delta: float, step: float) -> void:
	var was_airborne: bool = _jumped or not is_on_floor()
	var next: float = _rise_speed - (RISE if _rise_speed > 0.0 else FALL) * delta * error_scale
	if is_on_floor() and _rise_speed <= 0.0:
		next = -1.0
	velocity.y = (_rise_speed + next) * 0.5
	_rise_speed = next
	floor_snap_length = 0.0 if _rise_speed > 0.0 else 0.1
	move_and_slide()
	if not is_on_floor():
		_air_frames += step
		return
	_rise_speed = 0.0
	_air_frames = 0.0
	_jumped = false
	_air_jumps = 0
	_air_dashes = 0
	if was_airborne:
		landed.emit()
