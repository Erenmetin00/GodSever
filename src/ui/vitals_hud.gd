class_name VitalsHud extends CanvasLayer
## The player's vitality. Lost vitality stays visible for a moment, so a hit can be read afterwards.

@export var trail_hold_seconds: float = 0.5
@export var trail_share_per_second: float = 0.6

var _health: HealthComponent
var _trail: DamageTrail

@onready var _fill: Control = %Fill
@onready var _trail_fill: Control = %Trail


func _ready() -> void:
	_trail = DamageTrail.new(trail_hold_seconds, trail_share_per_second)
	_show_share(1.0)


## May be called again for another actor, and before the actor is in the tree.
func bind(actor: CombatActor) -> void:
	if not actor.is_node_ready():
		await actor.ready
	if not is_node_ready():
		await ready
	if is_instance_valid(_health):
		_health.changed.disconnect(_on_health_changed)
	_health = actor.health
	_health.changed.connect(_on_health_changed)
	_trail.snap(_health.current / _health.maximum)
	_show_share(_trail.value)


func shown_share() -> float:
	return _fill.anchor_right


func trail_share() -> float:
	return _trail_fill.anchor_right


func _process(delta: float) -> void:
	_trail.advance(delta)
	_trail_fill.anchor_right = _trail.value


func _on_health_changed(current: float, maximum: float) -> void:
	_trail.set_target(current / maximum)
	_show_share(current / maximum)


func _show_share(share: float) -> void:
	_fill.anchor_right = share
	_trail_fill.anchor_right = _trail.value
