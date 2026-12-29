class_name FlashLimiter extends RefCounted
## At most a number of bright flashes per second (Art Direction 6). Flashes of the same moment are one flash.

var _limit: int
var _time: float = 0.0
var _moments: PackedFloat64Array = []


func _init(per_second: int) -> void:
	_limit = per_second


func advance(delta: float) -> void:
	_time += delta


## True if a full flash is allowed now; it is counted then.
func request() -> bool:
	while not _moments.is_empty() and _time - _moments[0] >= 1.0:
		_moments.remove_at(0)
	if not _moments.is_empty() and is_equal_approx(_moments[-1], _time):
		return true
	if _moments.size() >= _limit:
		return false
	_moments.append(_time)
	return true
