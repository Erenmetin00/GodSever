class_name CameraRig extends Node3D
## STUB, owner: camera agent. Runs in _process on the interpolated target transform.

@export var config: CameraConfig
@export var target: Node3D
@export var targeting: TargetingService

## Callable(delta: float) -> Vector2, see PlayerInput.consume_look().
var look_provider: Callable


func view_yaw() -> float:
	return 0.0


func view_forward() -> Vector3:
	return Vector3.FORWARD


func view_origin() -> Vector3:
	return global_position


## Jumps to the ideal position without smoothing, after teleports.
func snap() -> void:
	pass
