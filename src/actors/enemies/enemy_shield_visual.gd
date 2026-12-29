class_name EnemyShieldVisual extends Node3D
## G0 shield. In front of the body exactly while hits from the front are blocked, swung aside or hanging otherwise.

@export var raised: Transform3D
@export var lowered: Transform3D
@export var broken: Transform3D
## Share of the way per second is 1 - exp(-rate).
@export var pose_rate: float = 22.0

@onready var _enemy: Enemy = owner as Enemy


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	transform = raised


func _process(delta: float) -> void:
	if _enemy == null or _enemy.guard == null:
		return
	var wanted: Transform3D = lowered
	if _enemy.guard.is_broken() or _enemy.is_dead():
		wanted = broken
	elif _enemy.is_shield_raised():
		wanted = raised
	transform = transform.interpolate_with(wanted, 1.0 - exp(-pose_rate * delta))
