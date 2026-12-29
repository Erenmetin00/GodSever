class_name CountingBuffer extends InputBuffer
## A normal buffer that also remembers every press and the tick it arrived in.

var pushes: Array[Dictionary] = []


func push(action: StringName, direction: BufferedInput.Direction = BufferedInput.Direction.NEUTRAL) -> void:
	pushes.append({action = action, tick = Engine.get_physics_frames()})
	super(action, direction)


func ticks_of(action: StringName) -> Array[int]:
	var result: Array[int] = []
	for entry: Dictionary in pushes:
		if entry.action == action:
			result.append(entry.tick as int)
	return result
