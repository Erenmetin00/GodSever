class_name TargetPoint extends Marker3D
## Marks something that can be targeted. Emits defeated when it stops being a target.
## Points and services find each other through groups, so enemies need no reference to the service.

signal defeated

const GROUP := &"target_points"
const SERVICE_GROUP := &"targeting_services"

@export var is_boss: bool = false

var _is_defeated: bool = false


func _enter_tree() -> void:
	add_to_group(GROUP)
	if not _is_defeated:
		get_tree().call_group(SERVICE_GROUP, &"register", self)


func is_targetable() -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and not _is_defeated


func defeat() -> void:
	if _is_defeated:
		return
	_is_defeated = true
	defeated.emit()


## A defeated point cannot be revived, so a new one with the same name takes its place. Does nothing otherwise.
static func renew(old: TargetPoint) -> void:
	if old.is_targetable():
		return
	var fresh := TargetPoint.new()
	fresh.is_boss = old.is_boss
	fresh.position = old.position
	var parent: Node = old.get_parent()
	var point_name: StringName = old.name
	parent.remove_child(old)
	old.queue_free()
	fresh.name = point_name
	parent.add_child(fresh)
