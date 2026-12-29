class_name StickFlick extends RefCounted
## Detects a quick push of the right stick to one side. A slow push is camera movement, not a flick.

const CENTRE: float = 0.3
const EDGE: float = 0.7
const MAX_FRAMES: float = 6.0

## Frames since the stick left the centre.
var _travel_frames: float = 0.0
var _armed: bool = true


## stick: x = right, raw. Returns -1, 0 or +1.
func update(stick: Vector2, frames: float) -> int:
	if stick.length() < CENTRE:
		_armed = true
		_travel_frames = 0.0
		return 0
	_travel_frames += frames
	if not _armed or absf(stick.x) < EDGE:
		return 0
	# Only the way back to the centre arms it again, so one push never switches twice.
	_armed = false
	if _travel_frames > MAX_FRAMES or absf(stick.x) <= absf(stick.y):
		return 0
	return signi(roundi(stick.x))
