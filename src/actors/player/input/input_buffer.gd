class_name InputBuffer extends RefCounted
## PLACEHOLDER so that others can work, owner: input agent. No families, no priority. Contract: Combat Design 5.1, 5.2.

var _entries: Array[BufferedInput] = []


func push(action: StringName, direction: BufferedInput.Direction = BufferedInput.Direction.NEUTRAL) -> void:
	var entry := BufferedInput.new()
	entry.action = action
	entry.direction = direction
	entry.window_frames = 8.0
	_entries.append(entry)


func release(action: StringName) -> void:
	for entry: BufferedInput in _entries:
		if entry.action == action:
			entry.held = false


## Ages entries in real frames and drops expired ones.
func advance(frames: float) -> void:
	for entry: BufferedInput in _entries:
		entry.age_frames += frames
	_entries = _entries.filter(func(e: BufferedInput) -> bool: return e.age_frames <= e.window_frames)


## Lengthens every stored window, used for hitstop.
func extend_windows(frames: float) -> void:
	for entry: BufferedInput in _entries:
		entry.window_frames += frames


## Removes and returns the highest-priority entry whose action is legal; ties go to the newest. Null if none.
func consume(legal_actions: Array[StringName]) -> BufferedInput:
	for i: int in range(_entries.size() - 1, -1, -1):
		if _entries[i].action in legal_actions:
			return _entries.pop_at(i)
	return null


func has(action: StringName) -> bool:
	return _entries.any(func(e: BufferedInput) -> bool: return e.action == action)


func entries() -> Array[BufferedInput]:
	return _entries.duplicate()


func clear() -> void:
	_entries.clear()
