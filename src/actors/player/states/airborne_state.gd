class_name AirborneState extends PlayerState
## Rising and falling, with limited steering. After a launcher the rise follows the launched enemy instead.

var _quarry: CombatActor


func id() -> StringName:
	return Player.STATE_AIRBORNE


func exit(_intent: PlayerIntent) -> void:
	_quarry = null


## Aerial pursuit: until the top of this jump Kael flies towards `quarry` instead of following the stick, which is
## usually still held back from the launcher input. Null for a normal jump.
func pursue(quarry: CombatActor) -> void:
	_quarry = quarry


func can_attack() -> bool:
	return not _is_pursuing() or player.velocity.y <= player.combat_config.pursuit_attack_speed


func move(intent: PlayerIntent, frames: float) -> void:
	if _is_pursuing():
		_follow(frames)
		return
	var direction: Vector3 = intent.move_world()
	player.motor.face(direction, frames)
	player.motor.fly(direction * player.top_speed(), frames)


func after_contact() -> StringName:
	return player.locomotion_state()


func _is_pursuing() -> bool:
	if not is_instance_valid(_quarry) or _quarry.is_dead() or player.velocity.y <= 0.0:
		_quarry = null
	return _quarry != null


func _follow(frames: float) -> void:
	var way: Vector3 = Motor.horizontal_of(_quarry.global_position - player.global_position)
	var missing: float = maxf(way.length() - player.combat_config.pursuit_distance_m, 0.0)
	var speed: float = missing / CombatClock.frames_to_seconds(player.combat_config.pursuit_approach_frames)
	player.motor.face(way, frames)
	player.motor.set_horizontal(way.normalized() * minf(speed, player.config.run_speed))
	player.motor.fly(Vector3.ZERO, frames)
