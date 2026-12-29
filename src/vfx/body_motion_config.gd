class_name BodyMotionConfig extends Resource
## Body language of G0 actors, data/combat/feedback/body_motion.tres. Provisional until there are animations.

@export_group("Attacker")
## Stagger of an action that moves the body fully; weaker ones move it less, down to min_weight.
@export var full_stagger: float
@export var min_weight: float
@export var lean_back_deg: float
@export var lean_forward_deg: float
@export var twist_deg: float
@export var shift_m: float
@export var sink_m: float
## The body starts to drive forward this long before the first active frame and arrives this long after it.
@export var drive_lead_frames: float
@export var drive_follow_frames: float
## Half-life of what is left of the old pose when an action is cancelled.
@export var blend_frames: float
@export_group("Victim")
@export var shake_per_hitstop_m: float
@export var shake_limit_m: float
@export var shake_after_frames: float
@export var tilt_attack_frames: float
## Contact without a reaction (poise, guard).
@export var tilt_jolt_deg: float
@export var tilt_jolt_frames: float
@export var tilts_deg: Dictionary[HitData.Reaction, float]
@export var launch_frames: float
@export var death_tilt_deg: float
@export var death_frames: float
@export var flash_frames: float
