class_name HealthBar3D extends MeshInstance3D
## Health and poise or guard value above an enemy. Hidden until the first contact, fades out when nothing happens.
## Broken is a cracked diamond above the bar and a pale bar; it stays as long as the state does.

@export var visible_seconds: float = 4.0
@export var fade_seconds: float = 0.5
@export var trail_hold_seconds: float = 0.4
@export var trail_share_per_second: float = 0.8

var _actor: CombatActor
var _trail: DamageTrail
var _seconds_left: float = 0.0

@onready var _broken_mark: MeshInstance3D = $BrokenMark


func _ready() -> void:
	_trail = DamageTrail.new(trail_hold_seconds, trail_share_per_second)
	visible = false
	if owner is CombatActor:
		bind(owner as CombatActor)


func bind(actor: CombatActor) -> void:
	_actor = actor
	if not actor.is_node_ready():
		# Children are ready before the actor has collected its components.
		await actor.ready
	actor.health.changed.connect(_on_health_changed)
	actor.hit_received.connect(_on_hit_received)
	if actor is Enemy:
		(actor as Enemy).respawned.connect(_hide_now)
	_trail.snap(actor.health.current / actor.health.maximum)
	_show_values()


func opacity() -> float:
	return clampf(_seconds_left / fade_seconds, 0.0, 1.0)


func _process(delta: float) -> void:
	if not visible:
		return
	if _is_broken():
		_show_fully()
	_seconds_left -= delta
	_trail.advance(delta)
	if _seconds_left <= 0.0:
		visible = false
		return
	_show_values()


func _on_health_changed(current: float, maximum: float) -> void:
	var share: float = current / maximum
	if share >= 1.0:
		# Refilled: the bar has nothing more to say.
		_trail.snap(share)
		_seconds_left = minf(_seconds_left, fade_seconds)
	else:
		_trail.set_target(share)


func _on_hit_received(event: HitEvent) -> void:
	if event.result.is_contact():
		_show_fully()
		_show_values()


func _show_fully() -> void:
	_seconds_left = visible_seconds + fade_seconds
	visible = true


func _hide_now() -> void:
	_seconds_left = 0.0
	visible = false


func _is_broken() -> bool:
	return is_instance_valid(_actor) and _actor.is_broken()


func _show_values() -> void:
	set_instance_shader_parameter(&"trail", _trail.value)
	set_instance_shader_parameter(&"opacity", opacity())
	if not is_instance_valid(_actor):
		return
	set_instance_shader_parameter(&"health", _actor.health.current / _actor.health.maximum)
	var is_broken: bool = _actor.is_broken()
	_broken_mark.visible = is_broken
	set_instance_shader_parameter(&"is_broken", 1.0 if is_broken else 0.0)
	var enemy := _actor as Enemy
	var has_guard: bool = enemy != null and enemy.guard != null
	var poise: PoiseComponent = _actor.poise
	var has_poise: bool = poise != null and poise.maximum > 0.0
	set_instance_shader_parameter(&"is_guard", 1.0 if has_guard else 0.0)
	set_instance_shader_parameter(&"has_poise", 1.0 if has_guard or has_poise else 0.0)
	if has_guard:
		set_instance_shader_parameter(&"poise", 0.0 if enemy.guard.is_broken() else enemy.guard.current / enemy.guard.maximum)
	elif has_poise:
		set_instance_shader_parameter(&"poise", poise.current / poise.maximum)
