class_name AttackSelector extends RefCounted
## Chooses the action behind an attack press. Says what a press means, never when it is allowed: that is up to the
## states and ActionRunner.can_cancel().

const SLOT_LIGHT := &"l1"
const SLOT_HEAVY := &"h"
const SLOT_LAUNCHER := &"bh"
const SLOT_DASH := &"dl"
const SLOT_AIR := &"al1"

var _player: Player
var _air: AirBudget


func _init(player: Player, air: AirBudget) -> void:
	_player = player
	_air = air


## Actions of the stored attack presses that lead to an attack here and now. Presses that lead to none, such as Heavy
## in the air before the plunge exists, stay in the buffer, where they block nothing and may still fire after landing.
func legal_actions(buffer: InputBuffer) -> Array[StringName]:
	var result: Array[StringName] = []
	for press: BufferedInput in buffer.entries():
		if select(press) != null:
			result.append(press.action)
	return result


## Null if the press leads to nothing.
func select(press: BufferedInput) -> ActionData:
	if _player.weapon == null:
		return null
	match press.action:
		InputActions.LIGHT:
			return _light()
		InputActions.HEAVY:
			return _heavy(press.direction)
	return null


func note_started(action: ActionData) -> void:
	if action == _player.weapon.slot(SLOT_AIR):
		_air.has_attack_string = false


func _light() -> ActionData:
	var next: ActionData = _followup(InputActions.LIGHT)
	if next != null:
		return next
	if not _player.motor.grounded:
		return _opening(SLOT_AIR) if _air.has_attack_string else null
	return _opening(SLOT_DASH if _player.current_state() == Player.STATE_DASH else SLOT_LIGHT)


## A weapon without a launcher answers Back + Heavy with its neutral heavy, like Toward until TH exists.
func _heavy(direction: BufferedInput.Direction) -> ActionData:
	if not _player.motor.grounded or _player.current_state() == Player.STATE_DASH:
		return null
	if direction == BufferedInput.Direction.BACK and _player.weapon.slot(SLOT_LAUNCHER) != null:
		return _opening(SLOT_LAUNCHER)
	var next: ActionData = _followup(InputActions.HEAVY)
	return next if next != null else _opening(SLOT_HEAVY)


## An attack cancels into itself only through its string (Combat Design 5.3, rule 4).
func _opening(slot: StringName) -> ActionData:
	var action: ActionData = _player.weapon.slot(slot)
	return null if action == _player.runner.action else action


func _followup(input: StringName) -> ActionData:
	var running: ActionData = _player.runner.action
	if running == null or not running.followups.has(input):
		return null
	var next: ActionData = _player.weapon.find(running.followups[input])
	return next if next != null and next.is_air != _player.motor.grounded else null
