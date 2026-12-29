class_name AerialFraming extends RefCounted
## Extra camera distance in air combat, just enough to keep the ground below Kael in the picture (K-06).
## Plain jumps change nothing. Once widened, it stays until he lands, so that it does not pump with every hit.

var _config: CameraConfig
var _extra := SpringValue.new()
var _wanted: float = 0.0
var _is_active: bool = false


func _init(config: CameraConfig) -> void:
	_config = config


func reset() -> void:
	_extra.reset()
	_wanted = 0.0
	_is_active = false


## False means that nobody has to measure the height above ground.
func needs_height(is_fighting: bool) -> bool:
	return is_fighting or _is_active


## height: Kael's feet above the ground. pitch and fov_deg: of the picture. base: distance without this.
func advance(is_fighting: bool, height: float, pitch: float, fov_deg: float, base: float, delta: float) -> void:
	_is_active = is_fighting or (_is_active and height > _config.aerial_landed_height_m)
	if _is_active:
		var needed: float = needed_distance(height + _config.pivot_height_m, pitch, fov_deg, _config.aerial_safe_view)
		_wanted = maxf(_wanted, minf(needed, _config.aerial_max_distance_m) - base)
	else:
		_wanted = 0.0
	_extra.advance(_wanted, _config.aerial_widen_rate if _is_active else _config.aerial_return_rate, delta)


func extra_distance() -> float:
	return _extra.value


## Distance at which a point `drop` metres below the pivot is seen at `safe_view` of the lower half of the picture.
static func needed_distance(drop: float, pitch: float, fov_deg: float, safe_view: float) -> float:
	return drop * (cos(pitch) / (tan(deg_to_rad(fov_deg) * 0.5) * safe_view) + sin(pitch))
