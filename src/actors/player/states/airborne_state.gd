class_name AirborneState extends PlayerState
## Rising and falling, with limited steering.


func id() -> StringName:
	return Player.STATE_AIRBORNE


func move(intent: PlayerIntent, frames: float) -> void:
	var direction: Vector3 = intent.move_world()
	player.motor.face(direction, frames)
	player.motor.fly(direction * player.top_speed(), frames)
