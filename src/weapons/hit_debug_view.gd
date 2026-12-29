class_name HitDebugView extends MeshInstance3D
## Draws what the scanner tests: hurtboxes, and the weapon capsule at every sample of the last tick.
## Add it anywhere in the scene and set `enabled`. Shows the state of the simulation, so it stands still when paused
## and is up to one tick ahead of the interpolated models.

const HURTBOX_COLOR := Color(0.3, 0.9, 0.5)
const IDLE_COLOR := Color(0.55, 0.6, 0.7)
const ACTIVE_COLOR := Color(1.0, 0.35, 0.25)
## After every actor and the director.
const LATE_PRIORITY: int = 1000

@export var enabled: bool = false:
	set(value):
		enabled = value
		visible = value
		if is_inside_tree():
			refresh()

var _mesh := ImmediateMesh.new()
var _weapon := CapsuleShape3D.new()
## Instance id of an actor -> its transform one tick ago.
var _poses: Dictionary[int, Transform3D] = {}


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_physics_priority = LATE_PRIORITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	global_transform = Transform3D.IDENTITY
	mesh = _mesh
	visible = enabled
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = true
	material_override = material


func _physics_process(_delta: float) -> void:
	if enabled:
		refresh()


func refresh() -> void:
	_mesh.clear_surfaces()
	if not enabled:
		_poses.clear()
		return
	var lines := PackedVector3Array()
	var colors := PackedColorArray()
	var poses: Dictionary[int, Transform3D] = {}
	for node: Node in get_tree().root.find_children("*", "CombatActor", true, false):
		var actor: CombatActor = node as CombatActor
		_add_hurtboxes(actor, lines, colors)
		_add_weapon(actor, lines, colors)
		poses[actor.get_instance_id()] = actor.global_transform
	_poses = poses
	_draw(lines, colors)


func _add_hurtboxes(actor: CombatActor, lines: PackedVector3Array, colors: PackedColorArray) -> void:
	for node: Node in actor.find_children("*", "Area3D", true, false):
		var area: Area3D = node as Area3D
		if area.collision_layer & CombatActor.HURTBOX_LAYER == 0:
			continue
		for child: Node in area.get_children():
			var collision: CollisionShape3D = child as CollisionShape3D
			if collision != null and collision.shape != null and not collision.disabled:
				_add_shape(collision.shape, collision.global_transform, HURTBOX_COLOR, lines, colors)


func _add_weapon(actor: CombatActor, lines: PackedVector3Array, colors: PackedColorArray) -> void:
	var runner: ActionRunner = actor.runner
	if runner == null or runner.action == null or runner.action.path == null:
		return
	var path: HitPathData = runner.action.path
	ScanPose.fit(_weapon, path)
	var first: float = maxf(runner.previous_elapsed, runner.action.startup_frames)
	var last: float = minf(runner.elapsed, runner.action.last_active_frame())
	if last <= first:
		_add_shape(_weapon, ScanPose.capsule(path, runner.elapsed, actor.global_transform), IDLE_COLOR, lines, colors)
		return
	var before: Transform3D = _poses.get(actor.get_instance_id(), actor.global_transform)
	for frame: float in ScanPose.sample_frames(path, first, last):
		var weight: float = inverse_lerp(runner.previous_elapsed, runner.elapsed, frame)
		var pose: Transform3D = before.interpolate_with(actor.global_transform, weight)
		_add_shape(_weapon, ScanPose.capsule(path, frame, pose), ACTIVE_COLOR, lines, colors)


func _add_shape(shape: Shape3D, pose: Transform3D, color: Color, lines: PackedVector3Array,
		colors: PackedColorArray) -> void:
	var outline: ArrayMesh = shape.get_debug_mesh()
	if outline.get_surface_count() == 0:
		return
	for point: Vector3 in outline.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		lines.append(pose * point)
		colors.append(color)


func _draw(lines: PackedVector3Array, colors: PackedColorArray) -> void:
	if lines.is_empty():
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for i: int in lines.size():
		_mesh.surface_set_color(colors[i])
		_mesh.surface_add_vertex(lines[i])
	_mesh.surface_end()
