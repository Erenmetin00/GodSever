class_name DefenseComponent extends Node
## Keeps the defensive timers of one actor and describes them for the resolver. Stub, owner: Rules.
##
## Order within a tick: the owner calls advance(local frames) once in its move step, after the begin_/end_ calls of
## the same tick. A dodge or guard begun in this tick is therefore on frame 1 when hits are resolved.

@export var config: DefenseConfig


func begin_dodge(_is_air: bool, _has_iframes: bool) -> void:
	pass


func end_dodge() -> void:
	pass


## Remembers a failed parry, so mashing narrows the next window.
func begin_guard() -> void:
	pass


func end_guard() -> void:
	pass


func advance(_frames: float) -> void:
	pass


func set_armour(_armour: HitData.Reaction) -> void:
	pass


## Updates parry memory, immunity and Riposte after a resolved hit.
func note_result(_result: HitResult) -> void:
	pass


## True while the next attack may start as a Riposte.
func has_riposte() -> bool:
	return false


func consume_riposte() -> void:
	pass


func snapshot() -> DefenceState:
	return DefenceState.new()


func reset() -> void:
	pass
