class_name TargetingService extends Node
## STUB, owner: camera agent. Knows targets and the lock; knows nothing about the camera node.

signal lock_changed(target: TargetPoint)

var config: CameraConfig


func register(_point: TargetPoint) -> void:
	pass


func unregister(_point: TargetPoint) -> void:
	pass


func locked_target() -> TargetPoint:
	return null


## Best soft target for an attack, or null. input_direction is a world direction, may be zero.
func find_soft_target(_origin: Vector3, _facing: Vector3, _input_direction: Vector3, _view_origin: Vector3, _view_forward: Vector3) -> TargetPoint:
	return null


func toggle_lock(_origin: Vector3, _view_origin: Vector3, _view_forward: Vector3) -> void:
	pass


## side: -1 = next target to the left on screen, +1 = right.
func switch_target(_side: int, _view_origin: Vector3, _view_forward: Vector3) -> void:
	pass


## Once per physics tick: checks distance, occlusion and defeated targets.
func tick(_origin: Vector3, _frames: float) -> void:
	pass
