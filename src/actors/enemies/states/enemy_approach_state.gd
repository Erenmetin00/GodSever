class_name EnemyApproachState extends EnemyState
## Walks to the target.


func id() -> StringName:
	return Enemy.STATE_APPROACH


func is_free() -> bool:
	return true


func move(frames: float) -> void:
	var direction: Vector3 = enemy.to_target().normalized()
	enemy.motor.face(direction, frames)
	enemy.walk(direction * enemy.movement.run_speed, frames)
