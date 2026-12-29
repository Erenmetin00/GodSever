class_name GroundedState extends PlayerState
## Standing, running and sprinting.


func id() -> StringName:
	return Player.STATE_GROUNDED


func move(intent: PlayerIntent, frames: float) -> void:
	var direction: Vector3 = intent.move_world()
	player.motor.face(direction, frames)
	player.motor.run(direction * player.top_speed(), frames)
