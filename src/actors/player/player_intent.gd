class_name PlayerIntent extends RefCounted
## Everything the simulation may know about the player's input in one tick.
## Presses are not here; they live in the InputBuffer of the IntentSource.

## x = right, y = forward, length 0..1, relative to the view.
var move: Vector2 = Vector2.ZERO
## Yaw of the camera for the stick, in radians. Yaw 0 looks along -Z.
var view_yaw: float = 0.0
## Yaw of the picture. Under a lock it differs from view_yaw, because the camera looks past Kael's shoulder.
## NAN = the source knows no difference, see picture_yaw().
var screen_yaw: float = NAN
var dash_held: bool = false
var jump_held: bool = false
## Flat world direction to the locked target, zero without a lock. Part of the intent, so recordings contain it.
var lock_direction: Vector3 = Vector3.ZERO
## Flat world direction to the best soft target for an attack in this tick, zero without one. Only used without a lock.
var aim_direction: Vector3 = Vector3.ZERO


func picture_yaw() -> float:
	return view_yaw if is_nan(screen_yaw) else screen_yaw


## Movement direction on the ground plane in world space, length 0..1.
func move_world() -> Vector3:
	return Vector3(move.x, 0.0, -move.y).rotated(Vector3.UP, view_yaw)
