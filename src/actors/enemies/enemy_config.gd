class_name EnemyConfig extends Resource
## Everything that makes one kind of enemy, apart from its movement. Read-only at runtime.

enum Selection { WEIGHTED, CYCLE }

@export var max_health: float
## Only used when the scene has a PoiseComponent.
@export var max_poise: float = 0.0
@export_group("Reactions")
@export var get_up_frames: float
## Hits in the air hold the enemy this long and lift it by air_pop_m.
@export var air_hold_frames: float
@export var air_pop_m: float
@export var slam_speed: float
## 0 pushes straight away from the attacker, higher values lean towards the swing of the weapon.
@export var knockback_sweep_share: float
@export var death_slide_frames: float
@export_group("Distance")
@export var aggro_range_m: float
@export var lose_range_m: float
## Kept while waiting for the next attack.
@export var preferred_distance_m: float
@export var distance_band_m: float
@export var circle_speed: float
@export var back_off_speed: float
@export_group("Attacks")
@export var attacks: Array[EnemyAttackData]
@export var selection: Selection = Selection.WEIGHTED
@export var pause_min_frames: float
@export var pause_max_frames: float
## Least pause left after a hit. A hit never restarts the whole pause.
@export var pause_after_hit_frames: float
## An attack starts only when the target is at most this far off the facing.
@export var attack_angle_deg: float
@export_group("Practice")
## Fights from its place and walks back to it when pushed away.
@export var is_stationary: bool = false
@export var return_after_frames: float = 0.0
## 0 = never refills.
@export var refill_after_frames: float = 0.0
@export var is_immortal: bool = false
