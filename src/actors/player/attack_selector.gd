class_name AttackSelector extends RefCounted
## Chooses the action behind an attack press. Says what a press means, never when it is allowed: that is up to the
## states and ActionRunner.can_cancel().

const SLOT_LIGHT := &"l1"
const SLOT_HEAVY := &"h"
const SLOT_LAUNCHER := &"bh"
const SLOT_DASH := &"dl"
const SLOT_AIR := &"al1"
const SLOT_CHARGED := &"hc"
const SLOT_TOWARD := &"th"
const SLOT_PLUNGE := &"ah"
const SLOT_ART := &"wa"

var _player: Player
var _air: AirBudget
## Last attack with a pause branch, remembered beyond its end (plan, I-21). Null when anything else came after it.
var _paused_action: ActionData
## Authored frames since its start; goes on counting when it has ended.
var _paused_elapsed: float = 0.0


func _init(player: Player, air: AirBudget) -> void:
	_player = player
	_air = air


## Actions of the stored attack presses that lead to an attack here and now. Presses that lead to none, such as the
## Weapon Art in the air, stay in the buffer, where they block nothing and may still fire after landing.
func legal_actions(buffer: InputBuffer, can_attack: bool, can_use_art: bool) -> Array[StringName]:
	var result: Array[StringName] = []
	for press: BufferedInput in buffer.entries():
		var is_free: bool = can_use_art if press.action == InputActions.WEAPON_ART else can_attack
		if is_free and select(press) != null:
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
		InputActions.WEAPON_ART:
			return _opening(SLOT_ART) if _stands() else null
	return null


func note_started(action: ActionData) -> void:
	if action == _player.weapon.slot(SLOT_AIR):
		_air.has_attack_string = false
	_paused_action = action if action.pause_followup != &"" and not action.is_finisher() else null
	_paused_elapsed = _player.runner.elapsed


## Call with the frames the runner gets, in the same tick.
func advance(frames: float) -> void:
	_paused_elapsed += frames


## Dash, jump, guard or a hit came in between.
func forget_string() -> void:
	_paused_action = null


func is_neutral_heavy(action: ActionData) -> bool:
	return action != null and action == _player.weapon.slot(SLOT_HEAVY)


## On the ground and not in a dash, which only Light may leave with an attack.
func _stands() -> bool:
	return _player.motor.grounded and _player.current_state() != Player.STATE_DASH


func _light() -> ActionData:
	var next: ActionData = _pause_branch()
	if next == null:
		next = _followup(InputActions.LIGHT)
	if next != null:
		return next
	if not _player.motor.grounded:
		return _opening(SLOT_AIR) if _air.has_attack_string else null
	return _opening(SLOT_DASH if _player.current_state() == Player.STATE_DASH else SLOT_LIGHT)


## A weapon without the directional attack answers with its neutral heavy.
func _heavy(direction: BufferedInput.Direction) -> ActionData:
	if _player.current_state() == Player.STATE_DASH:
		return null
	if not _player.motor.grounded:
		return _opening(SLOT_PLUNGE)
	if direction == BufferedInput.Direction.BACK and _player.weapon.slot(SLOT_LAUNCHER) != null:
		return _opening(SLOT_LAUNCHER)
	if direction == BufferedInput.Direction.TOWARD and _player.weapon.slot(SLOT_TOWARD) != null:
		return _opening(SLOT_TOWARD)
	var next: ActionData = _followup(InputActions.HEAVY)
	return next if next != null else _opening(SLOT_HEAVY)


## An attack cancels into itself only through its string (Combat Design 5.3, rule 4).
func _opening(slot: StringName) -> ActionData:
	var action: ActionData = _player.weapon.slot(slot)
	return null if action == _player.runner.action else action


## The branch of a string that a Light pressed after a pause takes, null outside the window.
func _pause_branch() -> ActionData:
	if _paused_action == null:
		return null
	var coming_frame: int = floori(_paused_elapsed + ActionRunner.EPSILON) + 1
	var pause: int = coming_frame - _paused_action.cancel_frame
	if pause < _paused_action.pause_first_frame or pause > _paused_action.pause_last_frame:
		return null
	return _continuation(_paused_action.pause_followup)


func _followup(input: StringName) -> ActionData:
	var running: ActionData = _player.runner.action
	if running == null or not running.followups.has(input):
		return null
	return _continuation(running.followups[input])


func _continuation(id: StringName) -> ActionData:
	var next: ActionData = _player.weapon.find(id)
	return next if next != null and next.is_air != _player.motor.grounded else null
