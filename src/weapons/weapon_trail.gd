class_name WeaponTrail extends MeshInstance3D
## Ribbon behind the blade during active frames. Built from the HitPathData the scanner uses, in fixed steps of the
## action's own time, so it has the same smooth shape at any frame rate and shows exactly what can hit.

## Kept below 60 % of a telegraph's brightness (Art Direction 6).
@export var color := Color(0.62, 0.6, 0.55, 0.42)
## Age at which a piece of the ribbon is gone, authored frames.
@export var fade_frames: float = 6.0
## Where the ribbon begins, share of the length from the grip. The outer part is the one that moves.
@export_range(0.0, 1.0) var inner_share: float = 0.4

const STEP_FRAMES: float = 0.25

var _mesh := ImmediateMesh.new()
var _action: ActionData
var _frame: float = 0.0
var _body: Transform3D
## Cross-sections in world space, oldest first.
var _inner: PackedVector3Array
var _outer: PackedVector3Array
var _ages: PackedFloat32Array


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _mesh
	if material_override == null:
		material_override = _default_material()


## Call once per rendered frame. `action` is null when none runs, `body` is the actor's displayed transform.
## `is_waiting`: the frame stands still but the actor falls, so the blade still sweeps the air.
func follow(action: ActionData, frame: float, body: Transform3D, delta: float, is_waiting: bool = false) -> void:
	var continues: bool = action != null and action == _action and frame >= _frame
	# In hitstop the ribbon stands still together with the blade.
	var is_moving: bool = continues and not is_waiting
	_grow_older(frame - _frame if is_moving else delta * CombatClock.FRAMES_PER_SECOND)
	if continues and is_waiting and frame > action.startup_frames and not _ages.is_empty():
		_body = body
		_append(frame, frame, body)
	elif continues:
		_append_sections(frame, body)
	_action = action
	_frame = frame
	_body = body
	_rebuild()


func section_count() -> int:
	return _ages.size()


## World positions of the blade's tip along the ribbon, oldest first.
func outer_points() -> PackedVector3Array:
	return _outer


func _grow_older(frames: float) -> void:
	var expired: int = 0
	for i: int in _ages.size():
		_ages[i] += frames
		expired += 1 if _ages[i] >= fade_frames else 0
	if expired > 0:
		_inner = _inner.slice(expired)
		_outer = _outer.slice(expired)
		_ages = _ages.slice(expired)


func _append_sections(frame: float, body: Transform3D) -> void:
	var from: float = maxf(_frame, _action.startup_frames)
	var to: float = minf(frame, _action.last_active_frame())
	if to <= from:
		return
	if _frame <= _action.startup_frames:
		_inner.clear()
		_outer.clear()
		_ages.clear()
		_append(from, frame, body)
	# Multiples of the step, so that the shape does not depend on when frames were rendered.
	var at: float = (floorf(from / STEP_FRAMES) + 1.0) * STEP_FRAMES
	while at < to:
		_append(at, frame, body)
		at += STEP_FRAMES
	_append(to, frame, body)


func _append(at: float, frame: float, body: Transform3D) -> void:
	var age: float = frame - at
	if age >= fade_frames:
		return
	var pose: Transform3D = _body.interpolate_with(body, inverse_lerp(_frame, frame, at))
	var path: HitPathData = _action.path
	var grip: Vector3 = path.grip_at(at)
	var blade: Vector3 = path.direction_at(at) * path.length_m
	_inner.append(pose * (grip + blade * inner_share))
	_outer.append(pose * (grip + blade))
	_ages.append(age)


func _rebuild() -> void:
	_mesh.clear_surfaces()
	if _ages.size() < 2:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in _ages.size():
		var strength: float = pow(1.0 - _ages[i] / fade_frames, 1.5)
		_mesh.surface_set_color(Color(color, 0.0))
		_mesh.surface_add_vertex(_inner[i])
		_mesh.surface_set_color(Color(color, color.a * strength))
		_mesh.surface_add_vertex(_outer[i])
	_mesh.surface_end()


static func _default_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	return material
