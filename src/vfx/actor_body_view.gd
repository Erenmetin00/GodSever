class_name ActorBodyView extends Node
## Body language for actors without animations. Put it below the actor's Visual and point `body_path` at a node
## that holds the body meshes but not the weapon: the weapon's path is the truth about the hit and must not move.
## Works in physics ticks after the simulation; the engine interpolates the result like every other transform.

## After CombatDirector, so that the pose belongs to the same tick as the place of the actor.
const UPDATE_PRIORITY: int = 100
const FLASH_MATERIAL: ShaderMaterial = preload("res://assets/vfx/hit_flash.tres")

@export var body_path: NodePath
@export var config: BodyMotionConfig

var _actor: CombatActor
var _body: Node3D
var _rest: Transform3D
var _meshes: Array[MeshInstance3D] = []
var _action: ActionData
var _pose: Vector3 = Vector3.ZERO
## Rest of the pose before the last change of action, fades out.
var _carry: Vector3 = Vector3.ZERO
var _tilt_direction: Vector3 = Vector3.ZERO
var _tilt_deg: float = 0.0
var _tilt_age: float = 0.0
var _tilt_frames: float = 0.0
var _is_down: bool = false
var _shake_direction: Vector3 = Vector3.ZERO
var _shake_m: float = 0.0
var _shake_age: float = 0.0
var _shake_frames: float = 0.0
var _flash: float = 0.0
## A flash set in this tick is shown once at full strength.
var _is_flash_new: bool = false


func _ready() -> void:
	process_physics_priority = UPDATE_PRIORITY
	_body = get_node_or_null(body_path) as Node3D if not body_path.is_empty() else null
	_actor = _find_actor()
	if _body == null or _actor == null or config == null:
		set_physics_process(false)
		return
	_rest = _body.transform
	if _body is MeshInstance3D:
		_meshes.append(_body as MeshInstance3D)
	for mesh: Node in _body.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(mesh as MeshInstance3D)
	_actor.hit_received.connect(_on_hit_received)


func _physics_process(_delta: float) -> void:
	update_pose(CombatClock.frames_per_tick(), _actor.local_frames)


## White flash on the body, 0..1. Called by FeedbackDirector, which knows the limits for flashes.
func flash(strength: float) -> void:
	_flash = clampf(strength, 0.0, 1.0)
	_is_flash_new = _flash > 0.0
	_show_flash()


## Back to the neutral pose at once, for respawns.
func reset() -> void:
	_action = null
	_pose = Vector3.ZERO
	_carry = Vector3.ZERO
	_tilt_frames = 0.0
	_shake_frames = 0.0
	_is_down = false
	flash(0.0)
	if _body != null:
		_body.transform = _rest


## One tick. Shake and flash run in real frames because they fill the hitstop, everything else in local ones.
func update_pose(real_frames: float, local_frames: float) -> void:
	if _is_down and not _actor.is_dead():
		reset()
	_shake_age += real_frames
	_tilt_age += local_frames
	_advance_attack(local_frames)
	_advance_flash(real_frames)
	_body.transform = _offset() * _rest


func _advance_flash(real_frames: float) -> void:
	if _is_flash_new:
		_is_flash_new = false
	elif _flash > 0.0:
		_flash = maxf(_flash - real_frames / config.flash_frames, 0.0)
		_show_flash()


func _advance_attack(local_frames: float) -> void:
	var runner: ActionRunner = _actor.runner
	var action: ActionData = runner.action if runner != null else null
	if action != _action:
		_carry += _pose
		_pose = Vector3.ZERO
		_action = action
		if action != null:
			_carry -= BodyMotion.attack_pose(action, runner.previous_elapsed, config)
	_carry *= pow(0.5, local_frames / config.blend_frames)
	if action != null:
		_pose = BodyMotion.attack_pose(action, runner.elapsed, config)


func _offset() -> Transform3D:
	var pose: Vector3 = _pose + _carry
	var lean := Basis.from_euler(Vector3(deg_to_rad(-pose.x), deg_to_rad(pose.y), 0.0))
	var shift := Vector3(0.0, -absf(pose.z) * config.sink_m, -pose.z * config.shift_m)
	var parent: Node3D = _body.get_parent() as Node3D
	var to_local: Basis = parent.global_basis.orthonormalized().inverse()
	if _shake_age < _shake_frames:
		shift += to_local * _shake_direction * _shake_m * BodyMotion.shake_share(_shake_age, _shake_frames)
	var share: float = 1.0 if _is_down else BodyMotion.tilt_share(_tilt_age, _tilt_frames, config)
	if _is_down:
		share = smoothstep(0.0, config.death_frames, _tilt_age)
	if _tilt_frames <= 0.0 or share <= 0.0:
		return Transform3D(lean, shift)
	var angle: float = deg_to_rad(_tilt_deg) * share
	# Turning around the feet would sink half of a lying body into the ground.
	shift.y += sin(angle) * _actor.body_radius_m
	var axis: Vector3 = Vector3.UP.cross(to_local * _tilt_direction).normalized()
	return Transform3D(Basis(axis, angle) * lean, shift)


func _on_hit_received(event: HitEvent) -> void:
	var result: HitResult = event.result
	if not result.is_contact():
		return
	var direction: Vector3 = _push_direction(event)
	_shake_direction = direction
	_shake_age = 0.0
	_shake_frames = result.hitstop_frames + config.shake_after_frames
	_shake_m = minf(result.hitstop_frames * config.shake_per_hitstop_m, config.shake_limit_m)
	if _is_down:
		return
	_tilt_direction = direction
	_tilt_age = 0.0
	if _actor.is_dead():
		_is_down = true
		_tilt_deg = config.death_tilt_deg
		_tilt_frames = config.death_frames
	elif result.reaction == HitData.Reaction.NONE:
		_tilt_deg = config.tilt_jolt_deg
		_tilt_frames = config.tilt_jolt_frames
	else:
		_tilt_deg = config.tilts_deg.get(result.reaction, config.tilt_jolt_deg)
		_tilt_frames = result.reaction_frames if result.reaction_frames > 0.0 else config.launch_frames


## Horizontal, half away from the attacker and half along the weapon: a side cut throws the body to the side.
func _push_direction(event: HitEvent) -> Vector3:
	var along: Vector3 = event.direction
	along.y = 0.0
	var away := Vector3.ZERO
	if is_instance_valid(event.attacker) and event.attacker.is_inside_tree():
		away = _actor.global_position - event.attacker.global_position
		away.y = 0.0
	var push: Vector3 = away.normalized() + along
	return push.normalized() if push.length() > 0.01 else _actor.global_basis.z


func _show_flash() -> void:
	for mesh: MeshInstance3D in _meshes:
		if not is_instance_valid(mesh):
			continue
		if _flash > 0.0 and mesh.material_overlay == null:
			mesh.material_overlay = FLASH_MATERIAL
		elif _flash <= 0.0 and mesh.material_overlay == FLASH_MATERIAL:
			mesh.material_overlay = null
		mesh.set_instance_shader_parameter(&"flash", _flash)


func _find_actor() -> CombatActor:
	var node: Node = get_parent()
	while node != null and node is not CombatActor:
		node = node.get_parent()
	return node as CombatActor
