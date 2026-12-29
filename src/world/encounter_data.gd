class_name EncounterData extends Resource
## A fight as a list of waves, data/encounters. Read-only at runtime.

@export var id: StringName
@export var waves: Array[EncounterWave]


func enemy_count() -> int:
	var count: int = 0
	for wave: EncounterWave in waves:
		count += wave.spawns.size()
	return count


## Most enemies that can be alive at once if the player kills only as many as the waves ask for.
func peak() -> int:
	var most: int = 0
	var left: int = 0
	for i: int in waves.size():
		if i > 0:
			left = mini(left, waves[i].begins_at_left)
		left += waves[i].spawns.size()
		most = maxi(most, left)
	return most
