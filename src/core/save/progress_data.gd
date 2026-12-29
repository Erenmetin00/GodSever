class_name ProgressData extends RefCounted
## What one save slot remembers. Version 1.

var completed_encounters: Array[StringName] = []
## Id of DefianceRank, not its number, because ranks may be added. Empty = none yet.
var best_rank: StringName = &""


func complete_encounter(id: StringName) -> void:
	if id not in completed_encounters:
		completed_encounters.append(id)


func has_completed(id: StringName) -> bool:
	return id in completed_encounters


## Returns true if this rank is better than the stored one.
func note_rank(rank: int, config: DefianceConfig) -> bool:
	if rank <= config.index_of(best_rank):
		return false
	best_rank = config.ranks[rank].id
	return true


func to_content() -> Dictionary:
	return {"completed_encounters": completed_encounters.map(func(id: StringName) -> String: return String(id)),
			"best_rank": String(best_rank)}


## Takes over what has the right type and leaves the rest at its default.
static func from_content(content: Dictionary) -> ProgressData:
	var data := ProgressData.new()
	var encounters: Variant = content.get("completed_encounters")
	if encounters is Array:
		for id: Variant in encounters:
			if id is String:
				data.complete_encounter(StringName(id as String))
	var stored_rank: Variant = content.get("best_rank")
	if stored_rank is String:
		data.best_rank = StringName(stored_rank as String)
	return data
