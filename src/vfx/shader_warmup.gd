class_name ShaderWarmup extends Node3D
## Draws every effect material once without anything to see. Otherwise the first hit of a session shows no
## effect, because its shaders are still being compiled. All shaders are transparent with their default values.

const FRAMES: int = 6
## Counts as visible wherever the camera looks.
const CULL_MARGIN_M: float = 16000.0

@export var materials: Array[ShaderMaterial]

var _frames_left: int = FRAMES


func _ready() -> void:
	var streaks: ArrayMesh = StreakMesh.build(ImpactStyle.new(), 1)
	for material: ShaderMaterial in materials:
		# The mesh formats in use: primitives and the streaks.
		for mesh: Mesh in [QuadMesh.new(), streaks]:
			var instance := MeshInstance3D.new()
			instance.mesh = mesh
			instance.material_override = material
			instance.extra_cull_margin = CULL_MARGIN_M
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(instance)


func _process(_delta: float) -> void:
	_frames_left -= 1
	if _frames_left <= 0:
		queue_free()
