class_name EncounterSpawn extends Resource
## One enemy of a wave.

@export var scene: PackedScene
## In the space of the encounter. The enemy looks at the middle.
@export var place: Vector3
## After the start of the wave.
@export var delay_frames: float = 0.0
