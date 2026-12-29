class_name DefianceRank extends Resource
## One row of the table in Combat Design 10.

## Stable forever, stored in saves.
@export var id: StringName
## Localisation key of the name.
@export var name_key: StringName
## Points from which the rank holds.
@export var points: float
@export var decay_per_second: float
@export var ichor_mult: float = 1.0
