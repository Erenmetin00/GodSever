class_name CameraImpulse extends RefCounted
## Short disturbance on top of the view: a rotation kick and a zoom. Never part of the view itself, so
## aiming, movement and targeting do not feel it and nothing can be left over when it ends.
##
## The kick is a damped spring that gets a push. It is solved exactly, so every frame rate shows the same curve.

## Below this the kick is over, in degrees and degrees per second.
const REST_DEG: float = 0.002
const REST_SPEED: float = 0.2

var _config: CameraConfig
## Degrees, x = up, y = to the right.
var _kick: Vector2 = Vector2.ZERO
var _speed: Vector2 = Vector2.ZERO
var _zoom_from: float = 0.0
var _zoom_peak: float = 0.0
var _zoom_age: float = 0.0
var _zoom_frames: float = 0.0


func _init(config: CameraConfig) -> void:
	_config = config


func reset() -> void:
	_kick = Vector2.ZERO
	_speed = Vector2.ZERO
	_end_zoom()


## A kick alone peaks at exactly `kick_deg`. Several kicks share the limit of the config.
func add_kick(kick_deg: Vector2) -> void:
	if _config.kick_frequency <= 0.0 or not kick_deg.is_finite():
		return
	var push: float = _speed_per_degree()
	_speed = (_speed + kick_deg * push).limit_length(_config.kick_limit_deg * push)


## The strongest running zoom wins; zooms are never summed.
func add_zoom(share: float, frames: float) -> void:
	var wanted: float = clampf(share, 0.0, _config.zoom_limit)
	if wanted <= 0.0 or frames <= 0.0 or wanted < zoom():
		return
	_zoom_from = zoom()
	_zoom_peak = wanted
	_zoom_age = 0.0
	_zoom_frames = frames


func advance(delta: float) -> void:
	_advance_kick(delta)
	if _zoom_frames > 0.0:
		_zoom_age += delta * CombatClock.FRAMES_PER_SECOND
		if _zoom_age >= _zoom_frames:
			_end_zoom()


## Degrees, x = up, y = to the right.
func kick() -> Vector2:
	return _kick.limit_length(_config.kick_limit_deg)


## Share of the field of view that is taken away.
func zoom() -> float:
	if _zoom_frames <= 0.0:
		return 0.0
	var attack: float = minf(_config.zoom_attack_frames, _zoom_frames * 0.5)
	if _zoom_age < attack:
		return lerpf(_zoom_from, _zoom_peak, _zoom_age / attack)
	return _zoom_peak * (1.0 - smoothstep(attack, _zoom_frames, _zoom_age))


func _advance_kick(delta: float) -> void:
	if _kick == Vector2.ZERO and _speed == Vector2.ZERO:
		return
	var decay: float = _config.kick_damping * _config.kick_frequency
	var swing: float = _swing()
	var fade: float = exp(-decay * delta)
	var c: float = cos(swing * delta)
	var s: float = sin(swing * delta)
	var inner: Vector2 = (_speed + _kick * decay) / swing
	var before: Vector2 = _kick
	_kick = fade * (before * c + inner * s)
	_speed = fade * ((inner * swing - before * decay) * c - (before * swing + inner * decay) * s)
	if _kick.length() < REST_DEG and _speed.length() < REST_SPEED:
		_kick = Vector2.ZERO
		_speed = Vector2.ZERO


## Damped angular frequency. The damping has to stay below 1, otherwise there is no spring back.
func _swing() -> float:
	return _config.kick_frequency * sqrt(1.0 - pow(minf(_config.kick_damping, 0.99), 2.0))


## Push that makes the spring peak at one degree.
func _speed_per_degree() -> float:
	var damping: float = minf(_config.kick_damping, 0.99)
	var peak_angle: float = acos(damping)
	return _config.kick_frequency * exp(damping / sqrt(1.0 - damping * damping) * peak_angle)


func _end_zoom() -> void:
	_zoom_from = 0.0
	_zoom_peak = 0.0
	_zoom_age = 0.0
	_zoom_frames = 0.0
