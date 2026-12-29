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


## Accelerates towards a horizontal speed; falls when there is no ground.
func walk(speed: Vector3, frames: float) -> void:
	if enemy.motor.grounded:
		enemy.motor.run(speed, frames)
	else:
		enemy.motor.fly(Vector3.ZERO, frames)


## Moves by exactly `offset` this tick; falls when there is no ground.
func shift(offset: Vector3, frames: float) -> void:
	var seconds: float = CombatClock.frames_to_seconds(frames)
	if enemy.motor.grounded:
		enemy.motor.glide(offset.normalized(), offset.length(), offset.length() / seconds)
	else:
		enemy.motor.set_horizontal(offset / seconds)
		enemy.motor.fly(offset / seconds, frames)
