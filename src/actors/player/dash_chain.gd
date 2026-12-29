class_name DashChain extends RefCounted
## Counts chained dashes, Combat Design 4: the third within 40 frames of the second has no i-frames.
## Times run from start to start, in the actor's own frames.

var _count: int = 0
var _since_last: float = INF


func advance(frames: float) -> void:
	_since_last += frames


## Call when a dash starts. Returns whether it has i-frames.
func add(config: DefenseConfig) -> bool:
	if _since_last > config.dash_chain_frames + ActionRunner.EPSILON:
		_count = 0
	_count += 1
	_since_last = 0.0
	return _count <= config.dash_chain_free


## Perfect dodge, respawn.
func clear() -> void:
	_count = 0
