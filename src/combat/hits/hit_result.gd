class_name HitResult extends RefCounted
## Outcome of one contact. Pure values, applied by CombatDirector and the actors.

enum Outcome { IGNORED, DODGED, PERFECT_DODGE, PERFECT_PARRY, GUARDED, GUARD_BROKEN, HIT }

var outcome: Outcome = Outcome.IGNORED
var damage: float = 0.0
var stagger: float = 0.0
## Allowed by the attack and the armour. Poise of regular enemies may still prevent it.
var reaction: HitData.Reaction = HitData.Reaction.NONE
var reaction_frames: float = 0.0
## Loss of guard value of a shielded enemy.
var guard_damage: float = 0.0
## A stance such as GS-WA swallowed the hit.
var was_absorbed: bool = false
## For attacker and defender.
var hitstop_frames: float = 0.0
var ichor: float = 0.0
## Dealt to the attacker, only bosses have a gauge for it (Phase 6).
var resolve_damage: float = 0.0
## Perfect dodge: scale and length of the slow on the attacker, 1 = none.
var attacker_slow: float = 1.0
var attacker_slow_frames: float = 0.0


## The weapon met something: strings may continue and launchers may be jump cancelled.
func is_contact() -> bool:
	return outcome in [Outcome.HIT, Outcome.GUARDED, Outcome.GUARD_BROKEN]


func hurts() -> bool:
	return damage > 0.0
