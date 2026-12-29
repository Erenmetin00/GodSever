class_name HitRequest extends RefCounted
## Everything the resolver may know about the attack side. No nodes.

var hit: HitData
var weapon_level_mult: float = 1.0
var charge_mult: float = 1.0
## Sum of essence, relic and Curse Release bonuses, capped by the resolver.
var bonus_sum: float = 0.0
## Riposte: 1.5.
var stagger_mult: float = 1.0
## Not the first connecting hit of a multi-hit action: only 1f of hitstop.
var is_later_hit: bool = false
