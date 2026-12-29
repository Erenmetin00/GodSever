class_name TargetPoint extends Marker3D
## STUB, owner: camera agent. Marks something that can be targeted. Emits defeated when it stops being a target.

signal defeated

@export var is_boss: bool = false


func is_targetable() -> bool:
	return is_inside_tree()


func defeat() -> void:
	defeated.emit()
