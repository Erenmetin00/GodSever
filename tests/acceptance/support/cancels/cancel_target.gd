class_name CancelTarget extends ProbeActor
## Takes hits, guards them like a raised shield, or lets them pass, and may always be severed.

signal severed_now

var contact: CancelRules.Contact = CancelRules.Contact.HIT
var was_severed: bool = false


static func make(parts: CombatKit) -> CancelTarget:
	var actor := CancelTarget.new()
	ActorParts.equip(actor, parts, 1.0e6)
	actor.push_weight = 0.0
	return actor


func defence_against(_event: HitEvent) -> DefenceState:
	var state := DefenceState.new()
	state.is_immune = contact == CancelRules.Contact.WHIFF
	state.is_shielded = contact == CancelRules.Contact.GUARDED
	return state


func is_broken() -> bool:
	return true


func begin_sever(_by: CombatActor) -> void:
	was_severed = true
	severed_now.emit()
