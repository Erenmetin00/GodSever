class_name GuardValueComponent extends Node
## Guard value of shielded enemies (Combat Design 8): at 0 the guard is broken for a while, then it is whole again.
## It does not recover before that.

signal broken
signal restored

## Same rounding as ActionRunner, so the break and the reaction to it end in the same tick.
const EPSILON: float = ActionRunner.EPSILON

@export var maximum: float = 0.0
@export var break_frames: float = 0.0

var current: float

var _broken_left: float = 0.0


func _ready() -> void:
	refill()


## Returns true if this hit broke the guard.
func take(guard_damage: float) -> bool:
	if is_broken():
		return false
	current = maxf(current - guard_damage, 0.0)
	if current > 0.0:
		return false
	_broken_left = break_frames
	broken.emit()
	return true


func is_broken() -> bool:
	return _broken_left > EPSILON


func broken_frames_left() -> float:
	return _broken_left


func advance(frames: float) -> void:
	if not is_broken():
		return
	_broken_left -= frames
	if not is_broken():
		refill()
		restored.emit()


func refill() -> void:
	_broken_left = 0.0
	current = maximum
