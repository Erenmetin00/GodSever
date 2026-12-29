class_name ImpactView extends Node3D
## One pooled impact: core for 1-3 frames, then streaks and ground dust. Real time, so it bursts while the
## two bodies are frozen by hitstop.

var _style: ImpactStyle
var _age: float = 0.0
var _frames: float = 0.0
## The frame in which it starts shows it at full brightness; time only passes from the next one on.
var _is_new: bool = false

@onready var _core: MeshInstance3D = $Core
@onready var _streaks: MeshInstance3D = $Streaks
@onready var _dust: MeshInstance3D = $Dust


func _ready() -> void:
	visible = false
	set_process(false)


## extra: x = size, y = brightness 0..1, z = height of the ground or NAN.
func start(style: ImpactStyle, mesh: ArrayMesh, place: Transform3D, tint: Color, extra: Vector3) -> void:
	_style = style
	_age = 0.0
	_is_new = true
	var has_dust: bool = style.dust_radius_m > 0.0 and is_finite(extra.z)
	_frames = maxf(style.core_frames, style.streak_frames if style.streaks > 0 else 0.0)
	if has_dust:
		_frames = maxf(_frames, style.dust_frames)
	global_transform = place
	_start_core(tint, extra)
	_start_streaks(mesh, tint, extra)
	_dust.visible = has_dust
	if has_dust:
		_dust.global_transform = Transform3D(Basis.IDENTITY, Vector3(place.origin.x, extra.z + 0.04, place.origin.z))
		_dust.set_instance_shader_parameter(&"radius", style.dust_radius_m * extra.x)
	_show_age()
	visible = true
	set_process(true)


## Frames until the effect is over.
func remaining() -> float:
	return maxf(_frames - _age, 0.0)


func _process(delta: float) -> void:
	if _is_new:
		_is_new = false
		return
	_age += delta * CombatClock.FRAMES_PER_SECOND
	if _age >= _frames:
		visible = false
		set_process(false)
		return
	_show_age()


func _start_core(tint: Color, extra: Vector3) -> void:
	_core.visible = _style.core != ImpactStyle.Core.NONE and extra.y > 0.0
	_core.set_instance_shader_parameter(&"shape", _style.core)
	_core.set_instance_shader_parameter(&"tint", Color(tint, extra.y))
	_core.set_instance_shader_parameter(&"size", _style.core_size_m * extra.x)


func _start_streaks(mesh: ArrayMesh, tint: Color, extra: Vector3) -> void:
	_streaks.visible = mesh != null
	_streaks.mesh = mesh
	_streaks.set_instance_shader_parameter(&"tint", tint)
	_streaks.set_instance_shader_parameter(&"streak",
			Vector4(_style.streak_length_m, _style.streak_width_m, _style.reach_m, _style.fall_m) * extra.x)


func _show_age() -> void:
	# Each part ends on its own; the longest one keeps the view alive.
	_core.visible = _core.visible and _age < _style.core_frames
	_streaks.visible = _streaks.visible and _age < _style.streak_frames
	_core.set_instance_shader_parameter(&"age", _share(_style.core_frames))
	_streaks.set_instance_shader_parameter(&"age", _share(_style.streak_frames))
	_dust.set_instance_shader_parameter(&"age", _share(_style.dust_frames))


func _share(frames: float) -> float:
	return clampf(_age / frames, 0.0, 1.0) if frames > 0.0 else 1.0
