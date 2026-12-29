class_name ImpactPool extends Node3D
## Fixed number of impact effects (cost class S, Performance Budget 5). The one closest to its end is reused.

const VIEW_SCENE: PackedScene = preload("res://scenes/vfx/impact_view.tscn")

@export var capacity: int = 12

var _views: Array[ImpactView] = []
var _meshes: Dictionary[ImpactStyle, ArrayMesh] = {}
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	for index: int in capacity:
		var view: ImpactView = VIEW_SCENE.instantiate()
		add_child(view)
		_views.append(view)


## ground_y: height for the dust ring, NAN = no ground below. brightness: 1 = full, lower if flashes are limited.
func play(style: ImpactStyle, at: Vector3, direction: Vector3, tint: Color, size: float, brightness: float,
		ground_y: float = NAN) -> void:
	if style == null or _views.is_empty():
		return
	if style not in _meshes and style.streaks > 0:
		_meshes[style] = StreakMesh.build(style, style.streaks)
	var chosen: ImpactView = _views[0]
	for view: ImpactView in _views:
		if view.remaining() < chosen.remaining():
			chosen = view
	chosen.start(style, _meshes.get(style), Transform3D(_basis_along(direction), at), tint,
			Vector3(size, brightness, ground_y))


func active_count() -> int:
	return _views.filter(func(view: ImpactView) -> bool: return view.remaining() > 0.0).size()


## -Z along the direction, turned randomly around it.
func _basis_along(direction: Vector3) -> Basis:
	var forward: Vector3 = direction.normalized() if direction.length() > 0.001 else Vector3.UP
	var up: Vector3 = Vector3.RIGHT if absf(forward.y) > 0.9 else Vector3.UP
	return Basis.looking_at(forward, up) * Basis(Vector3.BACK, _random.randf() * TAU)
