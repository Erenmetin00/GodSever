class_name AirBudget extends RefCounted
## What is left of the actions that ground contact refills: air jumps, air dashes, the
## aerial attack string and the coyote time.

const EPSILON := 0.001

var jumps: int = 0
var dashes: int = 0
## The string starts once per airtime, again after a double jump, so it cannot be used to hover.
var has_attack_string: bool = true

var _coyote_left: float = 0.0


func refill(config: MovementConfig) -> void:
	jumps = config.air_jumps
	dashes = config.air_dashes
	has_attack_string = true
	_coyote_left = config.coyote_frames


func age_coyote(frames: float) -> void:
	_coyote_left = maxf(_coyote_left - frames, 0.0)


func end_coyote() -> void:
	_coyote_left = 0.0


func has_coyote() -> bool:
	return _coyote_left > EPSILON
