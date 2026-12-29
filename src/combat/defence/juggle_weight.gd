class_name JuggleWeight extends RefCounted
## How much an enemy has been juggled since it last stood (Combat Design 6; plan, I-26). Fills up to LIMIT; what
## happens then is decided by the owner.

const LIMIT: float = 100.0

var _current: float = 0.0


func add(weight: float) -> void:
	_current = minf(_current + weight, LIMIT)


func is_full() -> bool:
	return _current >= LIMIT


## 0..1, for the darkening of the body.
func share() -> float:
	return _current / LIMIT


func clear() -> void:
	_current = 0.0
