class_name ChargeHold extends RefCounted
## The charge of a held Heavy (plan, I-20 and I-23): it grows while Kael stands still, then one dash or one jump may
## carry the reached level along. Knows how much is charged; PlayerActions decides when the attack starts.

enum Phase { NONE, HOLDING, CARRIED }

const EPSILON := ActionRunner.EPSILON

var phase: Phase = Phase.NONE
## The attack that the release starts.
var action: ActionData
var press: BufferedInput

var _player: Player
var _frames: float = 0.0
var _carried_frames: float = 0.0
var _level: int = 0
var _is_released: bool = false


func _init(player: Player) -> void:
	_player = player


func begin(charged_action: ActionData, heavy: BufferedInput) -> void:
	phase = Phase.HOLDING
	action = charged_action
	press = heavy
	# The hold so far were the first frames of the neutral heavy.
	_frames = charged_action.charge_levels[0].x
	_carried_frames = 0.0
	_level = 0
	_is_released = false
	_player.charge_started.emit()
	_update_level()


## A dash, a jump or a fall. The first one carries the charge, the second one ends it.
func note_evade() -> void:
	if phase == Phase.CARRIED:
		end(false)
	elif phase == Phase.HOLDING:
		phase = Phase.CARRIED


## Everything but running, dashing and jumping drops the charge.
func note_state(next: StringName) -> void:
	if phase == Phase.HOLDING and next == Player.STATE_AIRBORNE:
		note_evade()
	var is_kept: bool = next in [Player.STATE_DASH, Player.STATE_AIRBORNE]
	if phase == Phase.CARRIED:
		is_kept = is_kept or next == Player.STATE_GROUNDED
	if not is_kept:
		end(false)


## Start of a tick. True when the attack is due as soon as Kael is free for it.
func is_due() -> bool:
	if phase == Phase.NONE:
		return false
	if not press.held:
		_is_released = true
	var is_full: bool = phase == Phase.HOLDING and _frames >= _player.combat_config.charge_limit_frames - EPSILON
	return _is_released or is_full


func advance(frames: float) -> void:
	if phase == Phase.HOLDING:
		_frames += frames
		_update_level()
	elif phase == Phase.CARRIED and not _is_released:
		_carried_frames += frames
		if _carried_frames >= _player.combat_config.carried_charge_frames - EPSILON:
			end(false)


func end(is_released: bool) -> void:
	if phase == Phase.NONE:
		return
	phase = Phase.NONE
	_player.charge_ended.emit(is_released)


## 1-based, 0 without a charge.
func level() -> int:
	return _level if phase != Phase.NONE else 0


func frames() -> float:
	return _frames if phase != Phase.NONE else 0.0


## 0..1, 1 = releases by itself.
func progress() -> float:
	return clampf(frames() / _player.combat_config.charge_limit_frames, 0.0, 1.0)


func multiplier() -> float:
	return action.charge_levels[_level - 1].y


func _update_level() -> void:
	while _level < action.charge_levels.size() and _frames >= action.charge_levels[_level].x - EPSILON:
		_level += 1
		_player.charge_level_reached.emit(_level)
