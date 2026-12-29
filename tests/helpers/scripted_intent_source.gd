class_name ScriptedIntentSource extends IntentSource
## Test double: set `move`, `dash_held`, `view_yaw`, `lock_direction`, `aim_direction` directly and call press(), release() or tap().
## Presses reach the buffer in the next sample(), after aging, exactly like in PlayerInput.

var move: Vector2 = Vector2.ZERO
var view_yaw: float = 0.0
## NAN = like view_yaw.
var screen_yaw: float = NAN
var dash_held: bool = false
var jump_held: bool = false
var lock_direction: Vector3 = Vector3.ZERO
var aim_direction: Vector3 = Vector3.ZERO

var _pending: Array[Callable] = []


## The button stays held until release().
func press(
	action: StringName, direction: BufferedInput.Direction = BufferedInput.Direction.NEUTRAL
) -> void:
	_pending.append(func() -> void: buffer.push(action, direction))


func release(action: StringName) -> void:
	_pending.append(func() -> void: buffer.release(action))


## Down and up between two ticks.
func tap(action: StringName, direction: BufferedInput.Direction = BufferedInput.Direction.NEUTRAL) -> void:
	press(action, direction)
	release(action)


func sample() -> PlayerIntent:
	buffer.advance(CombatClock.frames_per_tick())
	for event: Callable in _pending:
		event.call()
	_pending.clear()
	var intent := PlayerIntent.new()
	intent.move = move
	intent.view_yaw = view_yaw
	intent.screen_yaw = screen_yaw
	intent.dash_held = dash_held
	intent.jump_held = jump_held
	intent.lock_direction = lock_direction
	intent.aim_direction = aim_direction
	return intent
