class_name EncounterWave extends Resource

@export var spawns: Array[EncounterSpawn]
## Begins as soon as at most this many enemies of the encounter are left. Ignored for the first wave.
@export var begins_at_left: int = 0
## Breather before the first enemy comes.
@export var pause_frames: float = 0.0
