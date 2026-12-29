class_name DefenseConfig extends Resource
## Universal defence and reaction numbers, data/combat/defense_config.tres (Combat Design 6, 7).

@export_group("Dodge")
@export var ground_iframes: Vector2i
@export var air_iframes: Vector2i
@export var ground_perfect: Vector2i
@export var air_perfect: Vector2i
@export var perfect_dodge_ichor: float
@export var perfect_dodge_slow: float
@export var perfect_dodge_slow_frames: float
@export var dash_chain_free: int
@export var dash_chain_frames: float
@export_group("Parry and guard")
@export var parry_window: Vector2i
@export var parry_window_narrowed: Vector2i
@export var parry_retry_frames: float
@export var parry_ichor: float
@export var parry_resolve_damage: float
@export var parry_resolve_damage_clash: float
@export var parry_hitstop_frames: float
@export var guard_damage_share: float
## Loss of guard value from GUARD_CRUSH attacks (Combat Design 8).
@export var guard_crush_mult: float
@export var guard_release_frames: float
@export var guard_break_frames: float
@export_group("Riposte")
@export var riposte_frames: float
@export var riposte_stagger_mult: float
@export_group("Damage")
@export var bonus_cap: float
@export var broken_mult: float
@export var later_hit_hitstop_frames: float
@export_group("Fairness")
@export var immunity_hits: int
@export var immunity_window_frames: float
@export var immunity_frames: float
@export_group("Reactions")
@export var flinch_frames: float
@export var stumble_frames: float
@export var knockdown_frames: float
@export var tech_roll_frame: float
