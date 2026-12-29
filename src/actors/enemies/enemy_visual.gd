class_name EnemyVisual extends Node3D
## G0 placeholder body and weapon. Only reads the simulation; may be removed at any time.

@export var body_color: Color = Color(0.45, 0.4, 0.36)
@export var has_weapon: bool = true
## Must equal the length of the attack paths, or the weapon lies about its reach.
@export var weapon_length_m: float = 1.0
## Weapon pose between actions, in actor space. Attack paths begin and end here.
@export var rest_grip: Vector3 = Vector3(0.35, 1.0, -0.25)
@export var rest_direction: Vector3 = Vector3(0.1, 0.6, -0.8)
@export var lying_height_m: float = 0.35
## On its knees while it is executed.
@export var severed_tilt: float = -0.35
@export var severed_sink_m: float = 0.4
## Share of the way to the wanted pose per second is 1 - exp(-rate).
@export var pose_rate: float = 18.0
## The body turns towards this colour while it is juggled, up to juggled_blend.
@export var juggled_color: Color = Color(0.05, 0.03, 0.07)
@export var juggled_blend: float = 0.85

var _enemy: Enemy
var _grip: Vector3
var _direction: Vector3
var _material := StandardMaterial3D.new()
var _shown_juggle: float = 0.0

@onready var _body: Node3D = $Body
@onready var _weapon: Node3D = $Weapon


func _ready() -> void:
	_enemy = get_parent() as Enemy
	_grip = rest_grip
	_direction = rest_direction.normalized()
	_weapon.visible = has_weapon
	# Posed every rendered frame; the engine must not smooth it a second time.
	_weapon.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_material.albedo_color = body_color
	for mesh: MeshInstance3D in $Body/Lean.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh.surface_get_material(0) == null:
			mesh.material_override = _material


func _process(delta: float) -> void:
	if _enemy == null or not _enemy.is_node_ready():
		return
	var blend: float = 1.0 - exp(-pose_rate * delta)
	_pose_body(blend)
	_pose_weapon(blend)
	_show_juggle_weight()


func _show_juggle_weight() -> void:
	var share: float = _enemy.juggle_share()
	if share != _shown_juggle:
		_shown_juggle = share
		_material.albedo_color = body_color.lerp(juggled_color, share * juggled_blend)


func _pose_weapon(blend: float) -> void:
	var runner: ActionRunner = _enemy.runner
	# In attacks the pose is exactly the path that hits; otherwise the weapon falls and lies with the body.
	var held_by := Transform3D.IDENTITY
	if runner.is_running() and runner.action.path != null:
		var frame: float = _shown_frame(runner)
		_grip = runner.action.path.grip_at(frame)
		_direction = runner.action.path.direction_at(frame)
	else:
		held_by = _body.transform
		_grip = _grip.lerp(rest_grip, blend)
		_direction = _direction.slerp(rest_direction.normalized(), blend).normalized()
	var up: Vector3 = Vector3.BACK if absf(_direction.y) > 0.99 else Vector3.UP
	_weapon.transform = held_by * Transform3D(Basis.looking_at(_direction, up).scaled_local(Vector3(1.0, 1.0, weapon_length_m)), _grip)


## Between the last two ticks, like the interpolated body. In hitstop nothing moves.
func _shown_frame(runner: ActionRunner) -> float:
	if _enemy.local_frames <= 0.0:
		return runner.elapsed
	return lerpf(runner.previous_elapsed, runner.elapsed, Engine.get_physics_interpolation_fraction())


## Lying and tumbling follow the state; ActorBodyView adds the answer to single hits below this node.
func _pose_body(blend: float) -> void:
	var tilt: float = 0.0
	var height: float = 0.0
	match _enemy.current_state():
		Enemy.STATE_LAUNCHED:
			tilt = PI * 0.35
		Enemy.STATE_KNOCKDOWN, Enemy.STATE_DEAD:
			tilt = PI * 0.5
			height = lying_height_m
		Enemy.STATE_SEVERED:
			tilt = severed_tilt
			height = -severed_sink_m
	# Leaning back is a turn around +X, because the front is -Z.
	_body.rotation.x = lerp_angle(_body.rotation.x, tilt, blend)
	_body.position.y = lerpf(_body.position.y, height, blend)
