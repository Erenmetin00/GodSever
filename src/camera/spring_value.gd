class_name SpringValue extends RefCounted
## One number that glides to its goal without overshooting. Its speed never jumps, so neither start nor end of a
## motion is visible as a jerk. Solved exactly, so every frame rate shows the same curve.

const REST: float = 0.00001

var value: float = 0.0
var _speed: float = 0.0


func reset(to: float = 0.0) -> void:
	value = to
	_speed = 0.0


## rate: higher = faster, after about 5 / rate seconds the goal is reached.
func advance(goal: float, rate: float, delta: float) -> float:
	var offset: float = value - goal
	if absf(offset) < REST and absf(_speed) < REST:
		reset(goal)
		return value
	var push: float = (_speed + rate * offset) * delta
	var fade: float = exp(-rate * delta)
	value = goal + (offset + push) * fade
	_speed = (_speed - rate * push) * fade
	return value
