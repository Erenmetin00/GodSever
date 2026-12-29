class_name EnemyCircleState extends EnemyState
## Waits for its moment: sidesteps around the target and backs off when it stands too close.


func id() -> StringName:
	return Enemy.STATE_CIRCLE


func is_free() -> bool:
	return true


func move(frames: float) -> void:
	var config: EnemyConfig = enemy.config
	var offset: Vector3 = enemy.to_target()
	var toward: Vector3 = offset.normalized()
	var error: float = (offset.length() - config.preferred_distance_m) / config.distance_band_m
	var sideways: Vector3 = toward.cross(Vector3.UP) * enemy.brain.circle_side
	var speed: Vector3 = toward * clampf(error, -1.0, 1.0) * config.back_off_speed
	enemy.motor.face(toward, frames)
	enemy.walk(speed + sideways * config.circle_speed, frames)
