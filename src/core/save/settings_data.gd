class_name SettingsData extends RefCounted
## Settings of the player, for all slots together. Version 1.

const MIN_GAME_SPEED: float = 0.7

## Shares 0..1.
var hitstop: float = 1.0
var camera_shake: float = 1.0
var rumble: float = 1.0
var flashes: float = 1.0
var sound: float = 1.0
## After a kill the lock moves on to the next target (plan I-31).
var lock_after_kill: bool = true
## MIN_GAME_SPEED..1 (Game Design 9).
var game_speed: float = 1.0


## Hitstop and game speed change the simulation; whoever owns the fight hands them on.
func apply_to(feedback: FeedbackSettings) -> void:
	feedback.hitstop = hitstop
	feedback.camera_motion = camera_shake
	feedback.rumble = rumble
	feedback.flashes = flashes
	feedback.sound = sound


func to_content() -> Dictionary:
	return {"hitstop": hitstop, "camera_shake": camera_shake, "rumble": rumble, "flashes": flashes, "sound": sound,
			"lock_after_kill": lock_after_kill, "game_speed": game_speed}


## Values outside their range are limited, wrong types keep the default.
static func from_content(content: Dictionary) -> SettingsData:
	var data := SettingsData.new()
	data.hitstop = _share(content, "hitstop")
	data.camera_shake = _share(content, "camera_shake")
	data.rumble = _share(content, "rumble")
	data.flashes = _share(content, "flashes")
	data.sound = _share(content, "sound")
	data.game_speed = _share(content, "game_speed", MIN_GAME_SPEED)
	var moves_on: Variant = content.get("lock_after_kill")
	if moves_on is bool:
		data.lock_after_kill = moves_on
	return data


static func _share(content: Dictionary, key: String, lowest: float = 0.0) -> float:
	var value: Variant = content.get(key)
	if value is float or value is int:
		return clampf(value as float, lowest, 1.0)
	return 1.0
