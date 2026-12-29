class_name DeadState extends PlayerState
## Lies where he fell until Player.revive().


func id() -> StringName:
	return Player.STATE_DEAD


func enter(_intent: PlayerIntent) -> void:
	player.motor.stop()


func can_jump() -> bool:
	return false


func can_dash() -> bool:
	return false


func can_guard() -> bool:
	return false


func can_attack() -> bool:
	return false


func move(_intent: PlayerIntent, frames: float) -> void:
	player.motor.carry(Vector3.ZERO, frames)
