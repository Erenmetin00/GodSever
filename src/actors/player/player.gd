class_name Player extends CharacterBody3D
## Wires clock, intent source, state machine and motor. Order within a tick: PHASE_1_PLAN, Contracts.

signal jumped(is_air_jump: bool)
signal landed
signal dash_started(is_air_dash: bool)
signal dash_ended
signal state_changed(previous: StringName, current: StringName)

const STATE_GROUNDED := &"grounded"
const STATE_AIRBORNE := &"airborne"
const STATE_DASH := &"dash"

@export var config: MovementConfig
## Set before adding to the tree in tests; otherwise a child IntentSource is used.
@export var intent_source: IntentSource

var clock: CombatClock
var motor: Motor

var _state: PlayerState
var _dash: DashState
var _states: Dictionary[StringName, PlayerState] = {}
var _air_jumps_left: int = 0
var _air_dashes_left: int = 0
var _coyote_left: float = 0.0
var _in_air: bool = false
var _sprinting: bool = false
## The world is only known once physics runs, so the first tick decides between ground and air.
var _ground_unknown: bool = true


func _ready() -> void:
	clock = $CombatClock
	motor = $Motor
	motor.setup(self, config)
	if intent_source == null:
		for child: Node in get_children():
			if child is IntentSource:
				intent_source = child
	_dash = DashState.new(self)
	_states = {
		STATE_GROUNDED: GroundedState.new(self),
		STATE_AIRBORNE: AirborneState.new(self),
		STATE_DASH: _dash,
	}
	_state = _states[STATE_GROUNDED]


func _physics_process(_delta: float) -> void:
	var has_source: bool = is_instance_valid(intent_source)
	var intent: PlayerIntent = intent_source.sample() if has_source else PlayerIntent.new()
	var frozen: bool = clock.is_in_hitstop()
	var frames: float = clock.advance()
	if frozen and has_source:
		# Buffers age in real time; the extension keeps hitstop from eating a press (Combat Design 5.1).
		intent_source.buffer.extend_windows(1.0 / CombatClock.ticks_per_frame())
	if frames <= 0.0:
		return
	if _ground_unknown:
		_find_ground(intent)
	if _state.is_finished():
		_finish_dash(intent)
	_sprinting = _sprinting and intent.dash_held and not intent.move.is_zero_approx()
	if has_source:
		_resolve_press(intent)
	if _in_air:
		_coyote_left = maxf(_coyote_left - frames, 0.0)
	_state.move(intent, frames)
	_update_contact(intent)


func current_state() -> StringName:
	return _state.id() if _state != null else STATE_GROUNDED


## 1-based authored frame of the running dash, 0 when not dashing.
func dash_frame() -> int:
	return _dash.frame() if current_state() == STATE_DASH else 0


func is_sprinting() -> bool:
	return _sprinting


## Moves without interpolation smear and clears motion state. Only position and yaw are used; the body stays upright.
func teleport(to: Transform3D) -> void:
	var intent := PlayerIntent.new()
	_change_state(STATE_GROUNDED, intent)
	motor.stop()
	_sprinting = false
	_in_air = false
	_ground_unknown = true
	global_transform = Transform3D(Basis(Vector3.UP, to.basis.get_euler().y), to.origin)
	reset_physics_interpolation()


func top_speed() -> float:
	return config.sprint_speed if _sprinting else config.run_speed


func has_jump() -> bool:
	return _has_ground_jump() or _air_jumps_left > 0


func has_dash() -> bool:
	return motor.grounded or _air_dashes_left > 0


func _has_ground_jump() -> bool:
	return motor.grounded or _coyote_left > DashState.FRAME_EPSILON


## All legal actions go into one call, so the buffer alone decides about priority.
func _resolve_press(intent: PlayerIntent) -> void:
	var legal: Array[StringName] = []
	if _state.can_dash():
		legal.append(InputActions.DASH)
	if _state.can_jump():
		legal.append(InputActions.JUMP)
	if legal.is_empty():
		return
	var press: BufferedInput = intent_source.buffer.consume(legal)
	if press == null:
		return
	if press.action == InputActions.DASH:
		_start_dash(intent)
	else:
		_start_jump(intent)


func _start_dash(intent: PlayerIntent) -> void:
	_sprinting = false
	if not motor.grounded:
		_air_dashes_left -= 1
	_change_state(STATE_DASH, intent)


func _finish_dash(intent: PlayerIntent) -> void:
	_try_sprint(intent)
	_change_state(STATE_GROUNDED if motor.grounded else STATE_AIRBORNE, intent)


## Holding dash when a ground dash ends starts the sprint.
func _try_sprint(intent: PlayerIntent) -> void:
	_sprinting = not _dash.is_air_dash and intent.dash_held and not intent.move.is_zero_approx()


func _start_jump(intent: PlayerIntent) -> void:
	var is_air_jump: bool = not _has_ground_jump()
	if current_state() == STATE_DASH:
		_try_sprint(intent)
	_change_state(STATE_AIRBORNE, intent)
	if is_air_jump:
		_air_jumps_left -= 1
		motor.jump(Motor.speed_for_height(config.double_jump_height_m, config.rise_gravity))
	else:
		motor.jump(config.jump_speed)
	_in_air = true
	_coyote_left = 0.0
	jumped.emit(is_air_jump)


func _find_ground(intent: PlayerIntent) -> void:
	_ground_unknown = false
	motor.probe_ground()
	_refill_air_actions()
	_in_air = not motor.grounded
	if _in_air:
		_coyote_left = 0.0
		_change_state(STATE_AIRBORNE, intent)


func _refill_air_actions() -> void:
	_air_jumps_left = config.air_jumps
	_air_dashes_left = config.air_dashes
	_coyote_left = config.coyote_frames


func _update_contact(intent: PlayerIntent) -> void:
	var has_landed: bool = _in_air and motor.grounded
	_in_air = not motor.grounded
	if motor.grounded:
		_refill_air_actions()
	if current_state() != STATE_DASH:
		_change_state(STATE_GROUNDED if motor.grounded else STATE_AIRBORNE, intent)
	if has_landed:
		landed.emit()


func _change_state(next: StringName, intent: PlayerIntent) -> void:
	var previous: StringName = _state.id()
	if previous == next:
		return
	_state.exit(intent)
	_state = _states[next]
	_state.enter(intent)
	state_changed.emit(previous, next)
	if previous == STATE_DASH:
		dash_ended.emit()
	if next == STATE_DASH:
		dash_started.emit(_dash.is_air_dash)
