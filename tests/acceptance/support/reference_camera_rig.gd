class_name ReferenceCameraRig extends Node3D
## Smallest rig that passes the camera course; proves that the course test can pass.
## With `ignores_walls` it is deliberately broken.

var config: CameraConfig
var target: Node3D
var look_provider: Callable
var ignores_walls: bool = false

var _yaw: float = 0.0
var _pitch: float = 0.0


func _ready() -> void:
	# It moves in _process, like the real rig. The engine warns about interpolated cameras that do.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(Camera3D.new())


func view_yaw() -> float:
	return _yaw


func view_origin() -> Vector3:
	return global_position


func snap() -> void:
	_place()


func _process(delta: float) -> void:
	var look: Vector2 = look_provider.call(delta)
	_yaw -= look.x
	_pitch = clampf(_pitch + look.y, deg_to_rad(config.min_pitch_deg), deg_to_rad(config.max_pitch_deg))
	_place()


func _place() -> void:
	var pivot: Vector3 = target.global_position + Vector3.UP * config.pivot_height_m
	basis = Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
	var motion: Vector3 = basis.z * config.distance_m
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = config.collision_radius_m
	query.shape = sphere
	query.transform.origin = pivot
	query.motion = motion
	query.collision_mask = CameraProbe.WALL_MASK
	var free: float = 1.0 if ignores_walls else get_world_3d().direct_space_state.cast_motion(query)[0]
	global_position = pivot + motion * free
