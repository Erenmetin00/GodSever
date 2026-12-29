class_name EnemyReturnState extends EnemyState
## Walks back to its place without turning away from it.


func id() -> StringName:
	return Enemy.STATE_RETURN


func is_free() -> bool:
	return true


func move(frames: float) -> void:
	var offset: Vector3 = enemy.to_home()
	var seconds: float = CombatClock.frames_to_seconds(frames)
	enemy.motor.face(-enemy.home.basis.z, frames)
	var step: Vector3 = offset.limit_length(enemy.movement.run_speed * seconds)
	enemy.shift(step, frames)
	if step.is_equal_approx(offset):
		# Arrived. Leftover speed would carry it past its place again.
		enemy.motor.stop()
