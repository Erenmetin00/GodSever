class_name HealthComponent extends Node

signal changed(current: float, maximum: float)
signal depleted

@export var maximum: float = 1.0

var current: float


func _ready() -> void:
	current = maximum


func is_depleted() -> bool:
	return current <= 0.0


func take(damage: float) -> void:
	if damage <= 0.0 or is_depleted():
		return
	current = maxf(current - damage, 0.0)
	changed.emit(current, maximum)
	if is_depleted():
		depleted.emit()


func refill() -> void:
	current = maximum
	changed.emit(current, maximum)
