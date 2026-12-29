class_name ReactionState extends PlayerState
## Flinch, stumble, knockdown and guard break: bound for exactly the frames of the hit, pushed along its direction.

var _reaction: HitData.Reaction = HitData.Reaction.NONE
var _duration: float = 0.0
var _elapsed: float = 0.0
var _launch_height_m: float = 0.0
var _push: Vector3


func id() -> StringName:
	return Player.STATE_REACTION


func prepare(event: HitEvent) -> void:
	var hit: HitData = event.request.hit
	_reaction = event.result.reaction
	_duration = event.result.reaction_frames
	_elapsed = 0.0
	_launch_height_m = hit.launch_height_m if _reaction == HitData.Reaction.LAUNCH else 0.0
	var direction: Vector3 = Motor.horizontal_of(event.direction)
	if direction.is_zero_approx():
		# Straight down: away from whoever struck.
		direction = Motor.horizontal_of(player.global_position - event.attacker.global_position)
	_push = direction.normalized() * hit.knockback_m


## A light tap must not shorten a knockdown that still runs.
func outlasts(result: HitResult) -> bool:
	return _duration - _elapsed > result.reaction_frames


func reaction() -> HitData.Reaction:
	return _reaction


func enter(_intent: PlayerIntent) -> void:
	player.motor.stop()
	if _launch_height_m > 0.0:
		player.motor.launch(_launch_height_m)
	player.reaction_started.emit(_reaction, _duration)


func exit(_intent: PlayerIntent) -> void:
	player.reaction_ended.emit()


func is_finished() -> bool:
	return _elapsed >= _duration - ActionRunner.EPSILON


func can_jump() -> bool:
	return false


## Tech roll (Combat Design 7.6).
func can_dash() -> bool:
	if _reaction != HitData.Reaction.KNOCKDOWN and _reaction != HitData.Reaction.LAUNCH:
		return false
	return _elapsed + 1.0 >= player.defense.config.tech_roll_frame - ActionRunner.EPSILON and super()


func can_guard() -> bool:
	return false


func can_attack() -> bool:
	return false


func move(_intent: PlayerIntent, frames: float) -> void:
	var before: float = _pushed_share()
	_elapsed = minf(_elapsed + frames, _duration)
	player.motor.carry(_push * (_pushed_share() - before), frames)


## 0..1, fast at first, so a hit looks like a hit and not like a slide.
func _pushed_share() -> float:
	if _duration <= 0.0:
		return 0.0
	return 1.0 - pow(1.0 - _elapsed / _duration, player.combat_config.knockback_ease)
