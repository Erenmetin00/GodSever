class_name DashState extends PlayerState
## Fixed distance in a fixed time. Speed falls evenly from a fast launch to the exit speed.

## Absorbs rounding when frames are summed from fractions of a tick.
const FRAME_EPSILON := 0.001

var is_air_dash: bool = false

var _has_iframes: bool = true
var _direction: Vector3
var _elapsed: float = 0.0
var _duration: float
var _distance: float
var _exit_speed: float


func id() -> StringName:
	return Player.STATE_DASH


## Metres covered after `elapsed` frames. Steps are differences of this curve, so their sum is always exact.
static func distance_at(elapsed: float, duration: float, distance: float, exit_speed: float) -> float:
	var launch_speed: float = _launch_speed(duration, distance, exit_speed)
	var time: float = CombatClock.frames_to_seconds(elapsed)
	var deceleration: float = (launch_speed - exit_speed) / CombatClock.frames_to_seconds(duration)
	return launch_speed * time - 0.5 * deceleration * time * time


## Even deceleration: the mean of launch and exit speed must be distance / time.
static func _launch_speed(duration: float, distance: float, exit_speed: float) -> float:
	return 2.0 * distance / CombatClock.frames_to_seconds(duration) - exit_speed


func enter(intent: PlayerIntent) -> void:
	var config: MovementConfig = player.config
	is_air_dash = not player.motor.grounded
	_elapsed = 0.0
	_duration = config.air_dash_frames if is_air_dash else config.ground_dash_frames
	_distance = config.air_dash_distance_m if is_air_dash else config.ground_dash_distance_m
	_direction = intent.move_world().normalized()
	# Without a direction the dash comes to rest, otherwise it flows into the run.
	_exit_speed = 0.0 if _direction.is_zero_approx() else config.run_speed
	if _direction.is_zero_approx():
		_direction = -player.global_basis.z
	_has_iframes = player.dash_chain.add(player.defense.config)
	player.defense.begin_dodge(is_air_dash, _has_iframes)


## Runs also when the dash is left early by a jump; the launch speed must not carry over.
func exit(intent: PlayerIntent) -> void:
	player.defense.end_dodge()
	var keeps_moving: bool = not is_finished() or not intent.move.is_zero_approx()
	player.motor.set_horizontal(_direction * player.config.run_speed if keeps_moving else Vector3.ZERO)


func is_finished() -> bool:
	return _elapsed >= _duration - FRAME_EPSILON


func can_jump() -> bool:
	return _plays_from(player.config.dash_jump_cancel_frame) and player.has_jump()


func can_dash() -> bool:
	return false


func can_guard() -> bool:
	return false


## Only after the i-frames, so an early press waits in the buffer and never costs protection.
func can_attack() -> bool:
	var config: PlayerCombatConfig = player.combat_config
	return _plays_from(config.air_dash_attack_frame if is_air_dash else config.dash_attack_frame)


func has_iframes() -> bool:
	return _has_iframes


func frame() -> int:
	return maxi(ceili(_elapsed - FRAME_EPSILON), 1)


func move(_intent: PlayerIntent, frames: float) -> void:
	var before: float = distance_at(_elapsed, _duration, _distance, _exit_speed)
	_elapsed = minf(_elapsed + frames, _duration)
	var step: float = distance_at(_elapsed, _duration, _distance, _exit_speed) - before
	player.motor.face(_direction, frames)
	player.motor.glide(_direction, step, step / CombatClock.frames_to_seconds(frames))


## Whether the coming tick, which plays the frame after the elapsed ones, has reached `first_frame`.
func _plays_from(first_frame: float) -> bool:
	return _elapsed + 1.0 >= first_frame - FRAME_EPSILON
