class_name ScriptedIntentSource extends IntentSource
## Test double: set `move`, `dash_held`, `view_yaw` directly and call press().
## Presses reach the buffer in the next sample(), after aging, exactly like in PlayerInput.

var move: Vector2 = Vector2.ZERO
var view_yaw: float = 0.0
var dash_held: bool = false
var jump_held: bool = false

var _pending: Array[StringName] = []


func press(action: StringName) -> void:
	_pending.append(action)


func sample() -> PlayerIntent:
	buffer.advance(1.0 / CombatClock.ticks_per_frame())
	for action: StringName in _pending:
		buffer.push(action)
	_pending.clear()
	var intent := PlayerIntent.new()
	intent.move = move
	intent.view_yaw = view_yaw
	intent.dash_held = dash_held
	intent.jump_held = jump_held
	return intent
