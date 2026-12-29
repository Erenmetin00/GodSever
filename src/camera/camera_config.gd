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
## Where the sweep upwards to the pivot starts, as a share of the pivot height: about the hips.
@export var pivot_start_share: float
## Directions beside the view that announce an obstacle before it is in the way.
@export var feeler_angles_deg: Array[float]
@export var feeler_reach_deg: float
## Speed at which the camera gives way to an obstacle that is not in the way yet.
@export var anticipation_rate: float
@export_group("Lock framing, provisional")
## Looks down past Kael by this much, otherwise he would hide the target.
@export var lock_tilt_deg: float
## Within this horizontal distance the direction to the target is noise: the yaw rests.
@export var lock_dead_radius_m: float
## From this horizontal distance on the view turns at full speed.
@export var lock_full_radius_m: float
## Share of half the field of view in which the target must stay despite the manual offset.
@export var lock_safe_view: float
@export_group("Shoulder while locked, provisional")
## Largest turn around Kael that uncovers the target; 0 = camera exactly behind him, as in Phase 2.
@export var shoulder_max_deg: float
## Half the width of a body, with a little air.
@export var shoulder_body_radius_m: float
## Distance to the target from which on the turn shrinks, and where it is gone.
@export var shoulder_fade_start_m: float
@export var shoulder_fade_end_m: float
@export var shoulder_rate: float
## A new lock keeps the side of the camera if it is at least this far off the line.
@export var shoulder_side_threshold_deg: float
## Manual offset to the other side that changes the side.
@export var shoulder_push_deg: float
## The side also changes when the other one has been freer by `shoulder_side_gain_m` for this long.
@export var shoulder_blocked_frames: float
@export var shoulder_side_gain_m: float
## Free distance at the shoulder as a share of the one behind Kael: no turn below the first, full turn above the second.
@export var shoulder_room_none: float
@export var shoulder_room_full: float
@export_group("Air combat, provisional")
@export var aerial_max_distance_m: float
## Share of the lower half of the picture that the ground below Kael may use.
@export var aerial_safe_view: float
@export var aerial_widen_rate: float
@export var aerial_return_rate: float
@export var aerial_landed_height_m: float
@export_group("Framed shot, provisional")
@export var shot_distance_m: float
## With less room than this there is no shot.
@export var shot_min_distance_m: float
@export var shot_height_m: float
@export var shot_pitch_deg: float
@export var shot_blend_in_frames: float
@export var shot_blend_out_frames: float
@export var shot_follow_rate: float
## Ends a shot nobody stopped.
@export var shot_max_frames: float
@export_group("Impulses from combat, provisional")
## Spring of the kick in radians per second; higher = snappier.
@export var kick_frequency: float
## 0 = swings forever, 1 = no swing back.
@export var kick_damping: float
@export var kick_limit_deg: float
@export var zoom_attack_frames: float
@export var zoom_limit: float
