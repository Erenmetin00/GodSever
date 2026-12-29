class_name EnemyDeadState extends EnemyReactionState
## Slides or falls to rest and stays there until respawn() or removal.


func id() -> StringName:
	return Enemy.STATE_DEAD


func is_finished() -> bool:
	return false
