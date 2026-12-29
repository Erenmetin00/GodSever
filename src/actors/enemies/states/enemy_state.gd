@abstract class_name EnemyState extends RefCounted
## One state of an enemy. States say what follows them; Enemy changes them and drives the components.

## Absorbs rounding when frames are summed from fractions of a tick.
const FRAME_EPSILON: float = 0.001

var enemy: Enemy
## Authored frames spent in this state.
var elapsed: float = 0.0


func _init(owner: Enemy) -> void:
	enemy = owner


@abstract func id() -> StringName


func enter() -> void:
	pass


func is_finished() -> bool:
	return false


## State that follows when this one is finished.
func next() -> StringName:
	return Enemy.STATE_IDLE


## True where the brain chooses the next state.
func is_free() -> bool:
	return false


@abstract func move(frames: float) -> void
