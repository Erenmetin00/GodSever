class_name MouseFlick extends RefCounted
## Detects a quick sideways mouse movement.
##
## Sums the motion while old motion fades, so the sum measures speed over the last few frames and does not depend on
## the tick rate or the mouse's report rate.

const HALF_LIFE_FRAMES: float = 3.0

var threshold_px: float = 150.0

var _recent: Vector2 = Vector2.ZERO
var _armed: bool = true


## motion: pixels since the last call. Returns -1, 0 or +1.
func update(motion: Vector2, frames: float) -> int:
	_recent = _recent * pow(0.5, frames / HALF_LIFE_FRAMES) + motion
	if not _armed:
		# The hand must almost stop before it can flick again.
		_armed = _recent.length() < threshold_px * 0.25
		return 0
	if absf(_recent.x) < threshold_px or absf(_recent.x) < 2.0 * absf(_recent.y):
		return 0
	_armed = false
	return 1 if _recent.x > 0.0 else -1


func reset() -> void:
	_recent = Vector2.ZERO
