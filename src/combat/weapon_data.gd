class_name WeaponData extends Resource

@export var id: StringName
## Slot of the Weapon Bible (l1, h, bh, dl, al1 ...) -> action.
@export var actions: Dictionary[StringName, ActionData]
@export var visual_scene: PackedScene


func slot(slot_name: StringName) -> ActionData:
	return actions.get(slot_name)


func find(id_to_find: StringName) -> ActionData:
	for action: ActionData in actions.values():
		if action.id == id_to_find:
			return action
	return null
