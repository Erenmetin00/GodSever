class_name EnemyAttackData extends Resource
## When an enemy may use an action, and how it aims it. Same idea as BossAttackData (Technical Architecture 7).

@export var action: ActionData
## Must equal the startup of the action (Combat Design 7.5).
@export var telegraph_frames: int
## Distances between the centres of both actors.
@export var min_range_m: float = 0.0
@export var max_range_m: float
@export var weight: float = 1.0
## Untracked frames right before the first active frame, so a late dodge is not followed.
@export var tracking_stop_frames: int = 8
## Preferred while the target runs straight away (EnemyConfig.retreat_mps).
@export var answers_retreat: bool = false
## The step into the attack leaves this much room between both bodies.
@export var keep_gap_m: float = 0.0
## 0 = may carry the enemy over a ledge.
@export var ledge_margin_m: float = 0.0
## A shield stays up for this many frames of the telegraph.
@export var shield_up_frames: int = 0


func is_in_range(distance_m: float) -> bool:
	return distance_m >= min_range_m and distance_m <= max_range_m
