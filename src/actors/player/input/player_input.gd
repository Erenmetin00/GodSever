class_name PlayerInput extends IntentSource
## STUB, owner: input agent. Reads devices through the InputMap.

signal lock_on_pressed
## -1 = left, +1 = right.
signal target_switch_requested(side: int)

## Returns the camera yaw in radians; wired by the scene.
var view_yaw_provider: Callable


func sample() -> PlayerIntent:
	push_error("not implemented")
	return PlayerIntent.new()


## Look motion since the last call in radians: x = yaw to the right, y = pitch up. Polled by the camera every rendered frame.
func consume_look(_delta: float) -> Vector2:
	return Vector2.ZERO
