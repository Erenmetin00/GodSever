class_name HitData extends Resource
## One hit window of an action. Frames count from the start of the action, 1-based and inclusive.

## Combat Design 7.4.
enum AttackClass { NORMAL, CRUSHING, UNPARRYABLE, CLASH }
## Rising strength up to LAUNCH. GUARD_BREAK is only produced by the resolver.
enum Reaction { NONE, FLINCH, STUMBLE, KNOCKDOWN, LAUNCH, GUARD_BREAK }

const FLAG_LAUNCH: int = 1
const FLAG_GUARD_CRUSH: int = 2
## Must not trigger anything further (essences, Phase 4).
const FLAG_DERIVED: int = 4
## Drives an airborne target to the ground.
const FLAG_SLAM: int = 8

## A target is hit once per group.
@export var group: int = 0
@export var first_frame: int
@export var last_frame: int
@export var power: float
@export var stagger: float
@export var attack_class: AttackClass = AttackClass.NORMAL
@export_flags("Launch", "Guard crush", "Derived", "Slam") var flags: int = 0
## Strongest reaction this hit can cause.
@export var reaction: Reaction = Reaction.FLINCH
@export var hitstop_frames: int = 3
## Distance the target is pushed away, metres.
@export var knockback_m: float = 0.0
@export var launch_height_m: float = 0.0
## Added to an airborne target: light 8, heavy 18, launcher 25 (Combat Design 6).
@export var juggle_weight: float = 8.0
@export var feedback: ImpactFeedbackData
