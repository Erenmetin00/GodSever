class_name GuardState extends PlayerState
## Guard and parry on the spot (Combat Design 7.3). DefenseComponent knows the windows; this state knows how long
## Kael is bound.
##
## A tap plays the whole parry window: "while held" begins only with the frame after it. So the length of the tap
## never decides whether a well-timed press parries.

var _elapsed: float = 0.0
var _has_parried: bool = false
var _is_recovering: bool = false
var _recovery_left: float = 0.0


func id() -> StringName:
	return Player.STATE_GUARD


func enter(_intent: PlayerIntent) -> void:
	_elapsed = 0.0
	_has_parried = false
	_is_recovering = false
	_recovery_left = 0.0
	player.defense.begin_guard()
	player.guard_started.emit()


func exit(_intent: PlayerIntent) -> void:
	if not _is_recovering:
		_lower()


## Successful parry: Kael is free at once. A hit that is only guarded afterwards binds him again.
func note_contact(outcome: HitResult.Outcome) -> void:
	_has_parried = outcome == HitResult.Outcome.PERFECT_PARRY


func is_recovering() -> bool:
	return _is_recovering


func decide() -> void:
	if _is_recovering or _is_held():
		return
	if _has_parried or _is_parry_over():
		_recovery_left = 0.0 if _has_parried else player.defense.config.guard_release_frames
		_is_recovering = true
		_lower()


func is_finished() -> bool:
	return _is_recovering and _recovery_left <= ActionRunner.EPSILON


func can_jump() -> bool:
	return _is_free() and super()


## Dash ranks above guard (Combat Design 5.2), so it leaves a held guard. The parry attempt and the recovery after
## letting go are still paid in full; otherwise a dash would erase the price of a mistimed parry.
func can_dash() -> bool:
	return (_is_free() or (not _is_recovering and _is_parry_over())) and super()


## Pressing again after a parry answers the next hit of a string.
func can_guard() -> bool:
	return _is_free() and super()


func can_attack() -> bool:
	return _is_free()


func move(_intent: PlayerIntent, frames: float) -> void:
	_elapsed += frames
	if _is_recovering:
		_recovery_left -= frames
	player.motor.run(Vector3.ZERO, frames)


func after_contact() -> StringName:
	return id() if player.motor.grounded else player.locomotion_state()


func _is_free() -> bool:
	return _has_parried and not _is_recovering


## Seen from the coming tick.
func _is_parry_over() -> bool:
	return floori(_elapsed + ActionRunner.EPSILON) + 1 > player.defense.config.parry_window.y


func _is_held() -> bool:
	return is_instance_valid(player.intent_source) and player.intent_source.buffer.is_held(InputActions.GUARD)


func _lower() -> void:
	player.defense.end_guard()
	player.guard_ended.emit()
