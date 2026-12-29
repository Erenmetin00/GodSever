class_name DefenceState extends RefCounted
## Snapshot of the defending side for one tick. No nodes.

enum Dodge { NONE, GROUND, AIR }

var is_dead: bool = false
## Fairness rule 4, Sever and similar: hits pass without any effect.
var is_immune: bool = false
var dodge: Dodge = Dodge.NONE
## 1-based frame of the running dodge. A dodge without i-frames is Dodge.NONE.
var dodge_frame: int = 0
## 1-based frame since guard was pressed, 0 = not guarding.
var guard_frame: int = 0
## Set after a failed parry, Combat Design 7.3.
var is_parry_narrowed: bool = false
var armour: HitData.Reaction = HitData.Reaction.NONE
var is_broken: bool = false
## A raised shield between the actor and this attack. Unlike Kael's guard it has no parry window.
var is_shielded: bool = false
## The next hit is absorbed: only this share of its damage and no reaction. 1 = nothing is absorbed.
var absorb_share: float = 1.0
var resist: float = 0.0
