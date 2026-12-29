class_name HitScanner extends Node
## Finds the actors a weapon passes through (Technical Architecture 6.5). Stub, owner: Hits.


## Forgets who was already hit. Called when an action starts.
func begin(_action: ActionData) -> void:
	pass


## Sweeps the path between two elapsed frame counts and appends one event per new target and hit group.
## `from_transform` and `to_transform` are the actor's poses at these moments.
func scan(_actor: CombatActor, _action: ActionData, _from_elapsed: float, _to_elapsed: float,
		_from_transform: Transform3D, _to_transform: Transform3D, _events: Array[HitEvent]) -> void:
	pass
