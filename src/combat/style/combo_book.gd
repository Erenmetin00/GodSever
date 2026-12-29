class_name ComboBook extends RefCounted
## Collects the combos of one session. No nodes, no files.
##
## What a combo is: at least MIN_LENGTH different actions in a row that all succeeded. Attacks succeed when they
## connect; perfect dodge, perfect parry and Sever count as actions too. The row ends when an attack misses, when
## Kael does nothing for a moment, or when an action comes that is already in it, which then opens the next row.
## Two combos are the same if one is the beginning of the other: L1 L2 L3 and L1 L2 L3 L4 are one combo.

const MIN_LENGTH: int = 3

## Longest form of each different combo -> how often it was played.
var found: Dictionary[String, int] = {}
## Seconds of the session when it was first played.
var first_seconds: Dictionary[String, float] = {}
## Every succeeded action -> how often.
var actions: Dictionary[StringName, int] = {}
var seconds: float = 0.0

var _row: Array[StringName] = []
## After a miss nothing counts until a new row begins.
var _is_void: bool = false


func advance(passed_seconds: float) -> void:
	seconds += passed_seconds


func succeed(id: StringName) -> void:
	actions[id] = actions.get(id, 0) + 1
	_begin_if_repeated(id)
	_row.append(id)


func miss(id: StringName) -> void:
	_begin_if_repeated(id)
	if not _is_void:
		_close()
	_is_void = true
	_row.append(id)


## Nothing happened for a moment.
func pause() -> void:
	if not _is_void:
		_close()
	_row.clear()
	_is_void = false


func different() -> int:
	return found.size()


func _begin_if_repeated(id: StringName) -> void:
	if id in _row:
		pause()


func _close() -> void:
	if _row.size() < MIN_LENGTH:
		return
	var text: String = " ".join(_row)
	for known: String in found.keys():
		if _begins_with(known, text):
			found[known] += 1
			return
	var count: int = 1
	var first: float = seconds
	for known: String in found.keys():
		if _begins_with(text, known):
			count += found[known]
			first = minf(first, first_seconds[known])
			found.erase(known)
			first_seconds.erase(known)
	found[text] = count
	first_seconds[text] = first


## Whole ids only: gs_l1 is not the beginning of gs_l10.
static func _begins_with(longer: String, shorter: String) -> bool:
	return (longer + " ").begins_with(shorter + " ")
