class_name CombatContext extends RefCounted
## Shared by all actors of one arena instead of a global event bus (Technical Architecture 6.1).
## Feedback, interface and debug tools listen here; the simulation never waits for them.

signal actor_added(actor: CombatActor)
signal actor_removed(actor: CombatActor)
signal hit_resolved(event: HitEvent)
## A Sever was carried through.
signal severed(attacker: CombatActor, victim: CombatActor)
signal action_started(actor: CombatActor, action: ActionData)

var actors: Array[CombatActor] = []
## All randomness of a fight comes from here, so a recording can be repeated.
var random := RandomNumberGenerator.new()
## 0..1, accessibility (Combat Design 6.2).
var hitstop_scale: float = 1.0
var tokens := AttackTokens.new()


func opponents_of(actor: CombatActor) -> Array[CombatActor]:
	return actors.filter(func(other: CombatActor) -> bool: return other.team != actor.team and not other.is_dead())
