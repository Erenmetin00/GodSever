class_name EnemyLaunchedState extends EnemyState
## In the air without control: thrown up, held by further hits, or driven down. Ends on the ground.

var _hold_left: float = 0.0
var _hold_offset: Vector3
## Juggled enough: only the ground ends this fall.
var _is_dropping: bool = false


func id() -> StringName:
	return Enemy.STATE_LAUNCHED


func enter() -> void:
	_hold_left = 0.0
	_is_dropping = false


func is_finished() -> bool:
	return enemy.motor.grounded


func next() -> StringName:
	return Enemy.STATE_KNOCKDOWN


func is_held() -> bool:
	return _hold_left > FRAME_EPSILON


## `push` is covered on the way up.
func throw_up(height_m: float, push: Vector3) -> void:
	var speed: float = Motor.speed_for_height(height_m, enemy.movement.rise_gravity)
	var rise_seconds: float = speed / enemy.movement.rise_gravity
	enemy.motor.set_horizontal(push / rise_seconds if rise_seconds > 0.0 else Vector3.ZERO)
	enemy.motor.jump(speed)


## Stops the fall and lifts a little, so that an aerial string keeps its target.
func hold(push: Vector3) -> void:
	_hold_left = enemy.config.air_hold_frames
	_hold_offset = push + Vector3.UP * enemy.config.air_pop_m
	enemy.motor.stop()


## Falls from here on, whatever hits it.
func drop() -> void:
	if _is_dropping:
		return
	_is_dropping = true
	_hold_left = 0.0
	enemy.motor.stop()


func slam() -> void:
	enemy.motor.stop()
	enemy.motor.jump(-enemy.config.slam_speed)


func move(frames: float) -> void:
	var held: float = minf(frames, _hold_left)
	if held > 0.0:
		var length: float = enemy.config.air_hold_frames
		var before: float = EnemyReactionState.pushed(1.0 - _hold_left / length)
		_hold_left -= held
		var after: float = EnemyReactionState.pushed(1.0 - _hold_left / length)
		enemy.motor.glide(_hold_offset.normalized(), _hold_offset.length() * (after - before), 0.0)
	if frames - held > FRAME_EPSILON:
		enemy.motor.fly(Vector3.ZERO, frames - held)
