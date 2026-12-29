class_name EnemyGetUpState extends EnemyState


func id() -> StringName:
	return Enemy.STATE_GET_UP


func is_finished() -> bool:
	return elapsed >= enemy.config.get_up_frames - FRAME_EPSILON


func move(frames: float) -> void:
	enemy.walk(Vector3.ZERO, frames)
