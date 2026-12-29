class_name PlayerIntent extends RefCounted
## Everything the simulation may know about the player's input in one tick.
## Presses are not here; they live in the InputBuffer of the IntentSource.

## x = right, y = forward, length 0..1, relative to the view.
var move: Vector2 = Vector2.ZERO
## Camera yaw in radians. Yaw 0 looks along -Z.
var view_yaw: float = 0.0
var dash_held: bool = false
var jump_held: bool = false


## Movement direction on the ground plane in world space, length 0..1.
func move_world() -> Vector3:
	return Vector3(move.x, 0.0, -move.y).rotated(Vector3.UP, view_yaw)
