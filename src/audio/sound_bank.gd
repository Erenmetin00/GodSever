class_name SoundBank extends Resource

@export var events: Dictionary[StringName, SoundEvent]


func find(id: StringName) -> SoundEvent:
	return events.get(id)
