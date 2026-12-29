class_name CombatClock extends Node
## Local time of one actor. Hitstop and slows scale this clock, never Engine.time_scale.
## Contract: Technical Architecture 6.4. Hitstop wins; among slows the strongest applies.

const FRAMES_PER_SECOND: float = 60.0

var _hitstop_frames: float = 0.0
var _slows: Dictionary[StringName, float] = {}


## Physics ticks per authored frame (1 at 60 Hz, 2 at 120 Hz).
static func ticks_per_frame() -> float:
	return Engine.physics_ticks_per_second / FRAMES_PER_SECOND


## Authored frames that pass per tick for everyone. Engine.time_scale is only used by the game speed
## option and debugging; it changes the engine's delta but not the number of ticks, so it is applied here.
static func frames_per_tick() -> float:
	return Engine.time_scale / ticks_per_frame()


static func frames_to_seconds(frames: float) -> float:
	return frames / FRAMES_PER_SECOND


## Overlapping hitstops use the longest one, never the sum.
func add_hitstop(frames: float) -> void:
	_hitstop_frames = maxf(_hitstop_frames, frames)


func set_slow(source: StringName, scale: float) -> void:
	_slows[source] = clampf(scale, 0.0, 1.0)


func clear_slow(source: StringName) -> void:
	_slows.erase(source)


func is_in_hitstop() -> bool:
	return _hitstop_frames > 0.0


func current_scale() -> float:
	if is_in_hitstop():
		return 0.0
	var scale: float = 1.0
	for value: float in _slows.values():
		scale = minf(scale, value)
	return scale


## Call exactly once per physics tick. Returns the authored frames that pass for this actor.
func advance() -> float:
	var real_frames: float = frames_per_tick()
	if is_in_hitstop():
		_hitstop_frames = maxf(_hitstop_frames - real_frames, 0.0)
		return 0.0
	return real_frames * current_scale()
