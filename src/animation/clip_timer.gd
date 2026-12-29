class_name ClipTimer extends RefCounted
## Age of something shown, in the actor's own frames. Counted per tick and read between two ticks, so a hitstop
## freezes it and it is smooth at any frame rate.

var _before: float = 0.0
var _now: float = 0.0
var _is_frozen: bool = false


## `at` = frames that count as already played.
func restart(at: float = 0.0) -> void:
	_before = at
	_now = at


func advance(local_frames: float) -> void:
	_is_frozen = local_frames <= 0.0
	_before = _now
	_now += local_frames


## Corrects the age if it is not inside `frame`, the 1-based frame someone else played last.
func follow(frame: int) -> void:
	if _now > frame or _now <= frame - 1.0:
		_now = frame


func elapsed() -> float:
	return _now


## `fraction` = place of the rendered moment between the last two ticks.
func shown(fraction: float) -> float:
	return _now if _is_frozen else lerpf(_before, _now, fraction)
