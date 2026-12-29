class_name EnemyReactionState extends EnemyState
## Flinch, stumble and guard break: pushed back hard at first, then braking, for exactly the reaction's length.

var reaction: HitData.Reaction = HitData.Reaction.NONE
var duration: float = 0.0

var _push: Vector3


## Call before the state is entered.
func prepare(kind: HitData.Reaction, frames: float, push: Vector3) -> void:
	reaction = kind
	duration = frames
	_push = push


## Share of the way covered after a share of the time: strong start, quick decay.
static func pushed(time_share: float) -> float:
	return 1.0 - pow(1.0 - clampf(time_share, 0.0, 1.0), 3.0)


func id() -> StringName:
	return Enemy.STATE_REACTION


func is_finished() -> bool:
	return elapsed >= duration - FRAME_EPSILON


func next() -> StringName:
	# Pushed over a ledge: from here on it falls.
	return Enemy.STATE_IDLE if enemy.motor.grounded else Enemy.STATE_LAUNCHED


func move(frames: float) -> void:
	enemy.shift(slide_step(_push, frames), frames)


func slide_step(push: Vector3, frames: float) -> Vector3:
	return push * (pushed(elapsed / duration) - pushed((elapsed - frames) / duration))
