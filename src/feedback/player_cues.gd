class_name PlayerCues extends RefCounted
## What the player tells about itself: movement, guard, charge, Sever, plunge. Signals it does not have are left out,
## so older actors and test actors work too.

## Something to see, hear and feel. ground_y = height for dust, NAN = none.
signal happened(profile: ImpactFeedbackData, place: Vector3, direction: Vector3, ground_y: float)

## State of the player in which a raised guard is heard.
const GUARD_STATE: StringName = &"guard"
const CHEST_M: float = 1.2

var _config: FeedbackConfig
var _sounds: SoundPlayer
var _player: CombatActor


func _init(config: FeedbackConfig, sounds: SoundPlayer) -> void:
	_config = config
	_sounds = sounds


## `player` may be null. Binding again replaces the old one.
func bind(player: CombatActor) -> void:
	for link: Array in _links():
		if _player.is_connected(link[0], link[1]):
			_player.disconnect(link[0], link[1])
	_player = player
	for link: Array in _links():
		_player.connect(link[0], link[1])


func _links() -> Array[Array]:
	if not is_instance_valid(_player):
		return []
	var links: Array[Array] = [
		[&"jumped", _on_jumped], [&"landed", _on_landed],
		[&"dash_started", _on_dash_started], [&"state_changed", _on_state_changed],
		[&"charge_level_reached", _on_charge_level_reached], [&"sever_started", _on_sever_started],
	]
	return links.filter(func(link: Array) -> bool: return _player.has_signal(link[0]))


func _on_jumped(_is_air_jump: bool) -> void:
	_sounds.play(_config.jump, _player.global_position)


## A plunge ends on the ground even if it meets nobody, so its weight must not depend on a hit.
func _on_landed() -> void:
	var action: ActionData = _player.runner.action if _player.runner != null else null
	if action == null or not action.is_plunge or _config.plunge_land == null:
		_sounds.play(_config.land, _player.global_position)
		return
	var tip: Vector3 = _weapon_tip()
	happened.emit(_config.plunge_land, Vector3(tip.x, _player.global_position.y + 0.15, tip.z), Vector3.UP,
			_player.global_position.y)


func _on_dash_started(_is_air_dash: bool) -> void:
	_sounds.play(_config.dash, _player.global_position)


func _on_state_changed(_previous: StringName, current: StringName) -> void:
	if current == GUARD_STATE:
		_sounds.play(_config.guard_up, _player.global_position + Vector3.UP)


func _on_charge_level_reached(level: int) -> void:
	if level >= 1 and level <= _config.charge_levels.size():
		happened.emit(_config.charge_levels[level - 1], _weapon_tip(), Vector3.UP, NAN)


func _on_sever_started(victim: CombatActor) -> void:
	if _config.sever_start == null or not is_instance_valid(victim):
		return
	var middle: Vector3 = (_player.global_position + victim.global_position) * 0.5 + Vector3.UP * CHEST_M
	happened.emit(_config.sever_start, middle, victim.global_position - _player.global_position, NAN)


## Where the blade is according to the running action, otherwise the chest.
func _weapon_tip() -> Vector3:
	var runner: ActionRunner = _player.runner
	if runner != null and runner.is_running() and runner.action.path != null:
		return _player.global_transform * runner.action.path.tip_at(runner.elapsed)
	return _player.global_position + Vector3.UP * CHEST_M
