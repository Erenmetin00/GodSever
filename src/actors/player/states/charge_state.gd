class_name ChargeState extends PlayerState
## Heavy is held: Kael stands and gathers strength, free to dash, guard and jump. ChargeHold counts.


func id() -> StringName:
	return Player.STATE_CHARGE


## Letting go is the attack; other attacks wait in the buffer.
func can_attack() -> bool:
	return false


func can_sever() -> bool:
	return player.motor.grounded


## Turns freely, but not to soft targets: without any input Kael must not spin round by himself.
func move(intent: PlayerIntent, frames: float) -> void:
	var is_locked: bool = not intent.lock_direction.is_zero_approx()
	player.motor.face(intent.lock_direction if is_locked else intent.move_world(), frames)
	player.motor.run(Vector3.ZERO, frames)


func after_contact() -> StringName:
	return id() if player.motor.grounded else player.locomotion_state()
