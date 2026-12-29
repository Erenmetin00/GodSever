class_name CameraCourse extends Node3D
## Acceptance course for the camera: 20 named places (children of "Points", at foot height).
## Geometry is built in code from primitives, so that every size is readable in one place.
## By hand: run this scene. Mouse turns, left/right arrow changes the place, Enter locks the boss box.

const GEOMETRY_LAYERS: int = 1 | 1 << 4
const COLUMNS: int = 5
const SPACING_M: float = 20.0
const POINT_NAMES: Array[StringName] = [
	&"open_field", &"wall_behind", &"corner", &"corridor", &"low_ceiling",
	&"thin_wall", &"pillar", &"stairs", &"ramp", &"ledge",
	&"doorway", &"archway", &"under_bridge", &"boss_side", &"acute_walls",
	&"colonnade", &"narrow_gap", &"closed_room", &"sloped_ceiling", &"rubble",
]
const RIG_SCENE: PackedScene = preload("res://scenes/camera/camera_rig.tscn")

var _hand_rig: CameraRig
var _hand_target: Node3D
var _hand_index: int = 0
var _mouse_motion: Vector2 = Vector2.ZERO

@onready var _points: Node3D = $Points
@onready var _geometry: Node3D = $Geometry


func _ready() -> void:
	_box(_grid_position(12) - Vector3(0.0, 0.5, 5.0), Vector3(130.0, 1.0, 110.0))
	for index: int in POINT_NAMES.size():
		var at: Vector3 = _grid_position(index)
		var foot: Vector3 = at
		var height: Variant = call("_build_" + POINT_NAMES[index], at)
		foot.y += height as float
		_add_point(POINT_NAMES[index], foot)
	if get_tree().current_scene == self:
		_start_by_hand()


func points() -> Array[Marker3D]:
	var result: Array[Marker3D] = []
	result.assign(_points.get_children())
	return result


func _grid_position(index: int) -> Vector3:
	return Vector3(index % COLUMNS, 0.0, floorf(float(index) / COLUMNS)) * SPACING_M


func _add_point(point_name: StringName, at: Vector3) -> void:
	var marker := Marker3D.new()
	marker.name = point_name
	marker.position = at
	_points.add_child(marker)


# Builders return the height of the point above the floor.

func _build_open_field(_at: Vector3) -> float:
	return 0.0


func _build_wall_behind(at: Vector3) -> float:
	_box(at + Vector3(0.0, 2.0, 0.75), Vector3(8.0, 4.0, 0.5))
	return 0.0


func _build_corner(at: Vector3) -> float:
	_box(at + Vector3(0.0, 2.0, 0.7), Vector3(8.0, 4.0, 0.4))
	_box(at + Vector3(0.7, 2.0, 0.0), Vector3(0.4, 4.0, 8.0))
	return 0.0


func _build_corridor(at: Vector3) -> float:
	for side: float in [-1.0, 1.0]:
		_box(at + Vector3(side * 1.2, 2.0, 0.0), Vector3(0.4, 4.0, 14.0))
	return 0.0


func _build_low_ceiling(at: Vector3) -> float:
	_box(at + Vector3(0.0, 2.0, 0.0), Vector3(10.0, 0.2, 10.0))
	return 0.0


func _build_thin_wall(at: Vector3) -> float:
	_box(at + Vector3(0.0, 2.0, 1.0), Vector3(8.0, 4.0, 0.02))
	return 0.0


func _build_pillar(at: Vector3) -> float:
	_cylinder(at + Vector3(0.0, 2.0, 1.8), 0.15, 4.0)
	return 0.0


func _build_stairs(at: Vector3) -> float:
	for step: int in 10:
		var height: float = 0.2 * (step + 1)
		_box(at + Vector3(0.0, height * 0.5, 1.5 - 0.3 * step), Vector3(3.0, height, 0.3))
	return 1.2


func _build_ramp(at: Vector3) -> float:
	# The surface passes through the point: the centre lies half a thickness below it, along the normal.
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(30.0))
	var surface: Vector3 = at + Vector3.UP * 1.5
	_box(surface - tilt.y * 0.2, Vector3(4.0, 0.4, 6.0), tilt)
	return 1.5


func _build_ledge(at: Vector3) -> float:
	_box(at + Vector3(0.0, 1.5, -2.6), Vector3(8.0, 3.0, 6.0))
	return 3.0


func _build_doorway(at: Vector3) -> float:
	for side: float in [-1.0, 1.0]:
		_box(at + Vector3(side * 2.6, 2.0, 0.0), Vector3(4.0, 4.0, 0.3))
	_box(at + Vector3(0.0, 3.1, 0.0), Vector3(1.2, 1.8, 0.3))
	return 0.0


func _build_archway(at: Vector3) -> float:
	for side: float in [-1.0, 1.0]:
		_box(at + Vector3(side * 1.5, 1.0, 0.0), Vector3(0.8, 2.0, 2.0))
	for step: int in 7:
		var angle: float = PI * step / 6.0
		var out := Vector3(cos(angle), sin(angle), 0.0)
		_box(at + Vector3.UP * 1.5 + out * 1.5, Vector3(0.8, 0.9, 2.0), Basis(Vector3.BACK, angle))
	return 0.0


func _build_under_bridge(at: Vector3) -> float:
	_box(at + Vector3(0.0, 2.6, 0.0), Vector3(12.0, 0.6, 3.0))
	for side: float in [-1.0, 1.0]:
		_box(at + Vector3(side * 3.0, 1.15, 0.0), Vector3(0.8, 2.3, 3.0))
	return 0.0


func _build_boss_side(at: Vector3) -> float:
	_box(at + Vector3(0.0, 2.1, -1.7), Vector3(2.4, 4.2, 2.4))
	var point := TargetPoint.new()
	point.is_boss = true
	point.position = at + Vector3(0.0, 2.4, -0.4)
	_geometry.add_child(point)
	return 0.0


func _build_acute_walls(at: Vector3) -> float:
	# Both walls start in one edge behind the point and open at 40 degrees.
	var edge: Vector3 = at + Vector3(0.0, 2.0, 1.3)
	for side: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.UP, deg_to_rad(side * 20.0))
		_box(edge + turn * Vector3(0.0, 0.0, -3.0), Vector3(0.1, 4.0, 6.0), turn)
	return 0.0


func _build_colonnade(at: Vector3) -> float:
	for side: float in [-1.0, 1.0]:
		for step: int in range(-3, 4):
			_cylinder(at + Vector3(side * 1.5, 2.0, step * 1.4), 0.25, 4.0)
	return 0.0


func _build_narrow_gap(at: Vector3) -> float:
	for side: float in [-1.0, 1.0]:
		_box(at + Vector3(side * 0.7, 2.0, 0.0), Vector3(0.5, 4.0, 6.0))
	return 0.0


func _build_closed_room(at: Vector3) -> float:
	for side: float in [-1.0, 1.0]:
		_box(at + Vector3(side * 1.6, 1.3, 0.0), Vector3(0.2, 2.6, 3.4))
		_box(at + Vector3(0.0, 1.3, side * 1.6), Vector3(3.4, 2.6, 0.2))
	_box(at + Vector3(0.0, 2.7, 0.0), Vector3(3.4, 0.2, 3.4))
	return 0.0


func _build_sloped_ceiling(at: Vector3) -> float:
	_box(at + Vector3(0.0, 2.3, 0.0), Vector3(8.0, 0.2, 8.0), Basis(Vector3.RIGHT, deg_to_rad(20.0)))
	return 0.0


func _build_rubble(at: Vector3) -> float:
	for step: int in 7:
		var angle: float = TAU * step / 7.0
		var tilt := Basis.from_euler(Vector3(0.5 * step, 0.9 * step, 0.3 * step))
		var out := Vector3(cos(angle), 0.0, sin(angle)) * (1.7 + 0.25 * (step % 3))
		_box(at + out + Vector3.UP * (0.6 + 0.4 * (step % 4)), Vector3(0.9, 1.3, 0.7), tilt)
	_cylinder(at + Vector3(-1.2, 2.3, 1.2), 0.2, 3.0, Basis(Vector3.RIGHT, 0.7))
	return 0.0


func _box(at: Vector3, size: Vector3, turn: Basis = Basis.IDENTITY) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var mesh := BoxMesh.new()
	mesh.size = size
	_body(Transform3D(turn, at), shape, mesh)


func _cylinder(at: Vector3, radius: float, height: float, turn: Basis = Basis.IDENTITY) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	_body(Transform3D(turn, at), shape, mesh)


func _body(place: Transform3D, shape: Shape3D, mesh: Mesh) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = GEOMETRY_LAYERS
	body.collision_mask = 0
	body.transform = place
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	body.add_child(visual)
	_geometry.add_child(body)


func _start_by_hand() -> void:
	_hand_target = Node3D.new()
	_hand_target.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_hand_target.position = points()[0].position
	add_child(_hand_target)
	_hand_rig = RIG_SCENE.instantiate()
	_hand_rig.target = _hand_target
	_hand_rig.targeting = TargetingService.new()
	_hand_rig.look_provider = _consume_mouse
	add_child(_hand_rig.targeting)
	add_child(_hand_rig)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _consume_mouse(_delta: float) -> Vector2:
	var motion: Vector2 = _mouse_motion * _hand_rig.config.mouse_sensitivity
	_mouse_motion = Vector2.ZERO
	return Vector2(motion.x, -motion.y)


func _physics_process(_delta: float) -> void:
	if _hand_rig != null:
		_hand_rig.targeting.tick(_hand_target.global_position, 1.0 / CombatClock.ticks_per_frame())


func _unhandled_input(event: InputEvent) -> void:
	if _hand_rig == null:
		return
	if event is InputEventMouseMotion:
		_mouse_motion += (event as InputEventMouseMotion).relative
	elif event.is_action_pressed(&"ui_accept"):
		_hand_rig.targeting.toggle_lock(_hand_target.global_position, _hand_rig.view_origin(), _hand_rig.view_forward())
	elif event.is_action_pressed(&"ui_cancel"):
		get_tree().quit()
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right"):
		_hand_index = wrapi(_hand_index + (1 if event.is_action_pressed(&"ui_right") else -1), 0, POINT_NAMES.size())
		_hand_target.global_position = points()[_hand_index].global_position
		_hand_rig.snap()
