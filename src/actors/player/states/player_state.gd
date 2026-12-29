@abstract class_name PlayerState extends RefCounted
## One state of Kael. Player decides about presses, the state says what is legal and moves the body.

var player: Player


func _init(owner: Player) -> void:
	player = owner


@abstract func id() -> StringName


func enter(_intent: PlayerIntent) -> void:
	pass


func exit(_intent: PlayerIntent) -> void:
	pass


## Start of a tick, before presses are resolved. Must not move the body.
func decide() -> void:
	pass


## True when the state has run its course; checked before presses are resolved.
func is_finished() -> bool:
	return false


func can_jump() -> bool:
	return player.has_jump()


func can_dash() -> bool:
	return player.has_dash()


## The design names no guard in the air (Combat Design 6, Aerial).
func can_guard() -> bool:
	return player.motor.grounded


func can_attack() -> bool:
	return true


func can_use_art() -> bool:
	return can_attack()


## The design gives Sever no cancel rule of its own; it follows the one for weapon arts.
func can_sever() -> bool:
	return player.motor.grounded and can_use_art()


## Everything but attacks and Sever, which also depend on the weapon or a victim.
func legal_actions() -> Array[StringName]:
	var legal: Array[StringName] = []
	if can_dash():
		legal.append(InputActions.DASH)
	if can_guard():
		legal.append(InputActions.GUARD)
	if can_jump():
		legal.append(InputActions.JUMP)
	return legal


@abstract func move(intent: PlayerIntent, frames: float) -> void


## State to be in after the body has moved, for states that depend on ground contact.
func after_contact() -> StringName:
	return id()
