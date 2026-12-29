class_name EnemyKnockdownState extends EnemyReactionState
## Lies on the ground, then gets up.


func id() -> StringName:
	return Enemy.STATE_KNOCKDOWN


func next() -> StringName:
	return Enemy.STATE_GET_UP if enemy.motor.grounded else Enemy.STATE_LAUNCHED
