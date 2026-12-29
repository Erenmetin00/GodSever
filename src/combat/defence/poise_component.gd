class_name PoiseComponent extends Node
## Poise of regular enemies (Combat Design 8): at 0 the enemy reacts and the value refills.

signal broken

@export var maximum: float = 0.0

var current: float


func _ready() -> void:
	refill()


## Returns true if this hit broke the poise.
func take(stagger: float) -> bool:
	current -= stagger
	if current > 0.0:
		return false
	refill()
	broken.emit()
	return true


func refill() -> void:
	current = maximum
