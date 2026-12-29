@abstract class_name PlayerState extends RefCounted
## One movement state. Player decides about presses, the state says what is legal and moves the body.

var player: Player


func _init(owner: Player) -> void:
	player = owner


@abstract func id() -> StringName


func enter(_intent: PlayerIntent) -> void:
	pass


func exit(_intent: PlayerIntent) -> void:
	pass


## True when the state has run its course; checked before presses are resolved.
func is_finished() -> bool:
	return false


func can_jump() -> bool:
	return player.has_jump()


func can_dash() -> bool:
	return player.has_dash()


@abstract func move(intent: PlayerIntent, frames: float) -> void
