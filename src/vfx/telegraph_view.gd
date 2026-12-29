class_name TelegraphView extends Node3D
## Shows the class of an enemy's coming attack by colour and shape. Reads the action in the actor's local time,
## so a slowed enemy also shows a slower telegraph. Never skipped and never reduced by settings.

@export var config: TelegraphConfig

var _actor: CombatActor

@onready var _symbol: MeshInstance3D = $Symbol
@onready var _glint: MeshInstance3D = $Glint


func _ready() -> void:
	_symbol.visible = false
	_glint.visible = false


## Null = shows nothing until the next actor.
func setup(actor: CombatActor) -> void:
	_actor = actor
	_symbol.visible = false
	_glint.visible = false


## Null while it waits for an enemy.
func shown_actor() -> CombatActor:
	return _actor


## The hit the defender has to answer next, null after the last one.
static func next_hit(action: ActionData, elapsed: float) -> HitData:
	var next: HitData = null
	for hit: HitData in action.hits:
		if hit.last_frame > elapsed and (next == null or hit.first_frame < next.first_frame):
			next = hit
	return next


## 0..1 of the time until the hit; the warning of a later hit starts when the one before it ends.
static func progress_of(action: ActionData, hit: HitData, elapsed: float) -> float:
	var from: float = 0.0
	for other: HitData in action.hits:
		if other.last_frame < hit.first_frame:
			from = maxf(from, other.last_frame)
	return clampf(inverse_lerp(from, maxf(hit.first_frame - 1.0, from + 0.001), elapsed), 0.0, 1.0)


func _process(_delta: float) -> void:
	var hit: HitData = null
	var elapsed: float = 0.0
	var is_acting: bool = is_instance_valid(_actor) and _actor.is_inside_tree() and _actor.runner != null
	if is_acting and _actor.runner.is_running():
		elapsed = _shown_elapsed()
		hit = next_hit(_actor.runner.action, elapsed)
	_symbol.visible = hit != null and hit.attack_class != HitData.AttackClass.NORMAL
	_glint.visible = hit != null and not _symbol.visible and _actor.runner.action.path != null
	if hit == null:
		return
	global_transform = _actor.get_global_transform_interpolated()
	if _symbol.visible:
		_show_symbol(hit, elapsed)
	elif _glint.visible:
		_show_glint(hit, elapsed)


## Between two ticks, like the bodies on screen. In hitstop nothing moves.
func _shown_elapsed() -> float:
	var runner: ActionRunner = _actor.runner
	if _actor.local_frames <= 0.0:
		return runner.elapsed
	return lerpf(runner.previous_elapsed, runner.elapsed, Engine.get_physics_interpolation_fraction())


func _show_symbol(hit: HitData, elapsed: float) -> void:
	var share: float = progress_of(_actor.runner.action, hit, elapsed)
	var appears: float = clampf(elapsed / config.fade_in_frames, 0.0, 1.0)
	var ends: float = 1.0 - clampf((elapsed - hit.first_frame) / config.fade_out_frames, 0.0, 1.0)
	_symbol.position = Vector3.UP * config.height_m
	_symbol.set_instance_shader_parameter(&"shape", hit.attack_class)
	_symbol.set_instance_shader_parameter(&"tint", config.colors.get(hit.attack_class, Color.WHITE))
	_symbol.set_instance_shader_parameter(&"size", config.size_m)
	_symbol.set_instance_shader_parameter(&"progress", share)
	_symbol.set_instance_shader_parameter(&"opacity", appears * ends)


func _show_glint(hit: HitData, elapsed: float) -> void:
	var distance: float = absf(hit.first_frame - config.glint_lead_frames - elapsed)
	var strength: float = 1.0 - smoothstep(0.0, config.glint_frames * 0.5, distance)
	_glint.position = _actor.runner.action.path.tip_at(elapsed)
	_glint.set_instance_shader_parameter(&"size", config.glint_size_m)
	_glint.set_instance_shader_parameter(&"opacity", strength)
