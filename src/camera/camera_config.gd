class_name CameraConfig extends Resource
## Values live in data/camera/camera_config.tres (Combat Design 12). Defaults are 0 on purpose.

@export var distance_m: float
@export var boss_distance_m: float
@export var fov_deg: float
@export var min_fov_deg: float
@export var max_fov_deg: float
@export var lock_break_distance_m: float
@export var lock_break_occluded_frames: float
@export var lock_manual_offset: float
@export var soft_target_range_m: float
@export var soft_target_angle_deg: float
@export var soft_weight_input: float
@export var soft_weight_distance: float
@export var soft_weight_screen: float
## Off: every kill ends the lock.
@export var retarget_on_kill: bool
## I-31: the next target after a kill must be this close to the view and to Kael, otherwise the lock ends.
@export var retarget_angle_deg: float
@export var retarget_distance_m: float
## Length of the turn to the next target after a kill.
@export var retarget_turn_frames: float
@export_group("Soft target while a string runs, provisional")
## A new target must rate this much better (0..1) than the one already aimed at.
@export var soft_keep_margin: float
## A stick points clearly at a target when it is this close to it ...
@export var soft_stick_aim_deg: float
## ... and every other target is further off by at least this.
@export var soft_stick_lead_deg: float
@export_group("Provisional, not in the design documents")
@export var pivot_height_m: float
@export var min_pitch_deg: float
@export var max_pitch_deg: float
@export var collision_radius_m: float
@export var min_distance_m: float
@export var return_speed_mps: float
@export var lock_turn_speed: float
@export var mouse_sensitivity: float
@export var stick_speed_deg: float
## Vertical lag that hides steps; the limit keeps jumps tight.
@export var height_smoothing_rate: float
@export var height_smoothing_limit_m: float
@export_group("Impulses from combat, provisional")
## Spring of the kick in radians per second; higher = snappier.
@export var kick_frequency: float
## 0 = swings forever, 1 = no swing back.
@export var kick_damping: float
@export var kick_limit_deg: float
@export var zoom_attack_frames: float
@export var zoom_limit: float
