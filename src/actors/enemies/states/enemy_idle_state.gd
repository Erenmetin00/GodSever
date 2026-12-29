class_name EnemyIdleState extends EnemyState
## Stands. Watches the target if there is one, otherwise looks where it was placed to look.


func id() -> StringName:
	return Enemy.STATE_IDLE


func is_free() -> bool:
	return true


func move(frames: float) -> void:
	enemy.walk(Vector3.ZERO, frames)
	if enemy.target != null and not enemy.config.attacks.is_empty():
		enemy.motor.face(enemy.to_target(), frames)
	elif enemy.config.is_stationary:
		enemy.motor.face(-enemy.home.basis.z, frames)
