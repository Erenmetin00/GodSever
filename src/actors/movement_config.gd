class_name MovementConfig extends Resource
## Values live in data/player/movement_config.tres (Combat Design 4). Defaults are 0 on purpose.

@export var run_speed: float
@export var sprint_speed: float
@export var acceleration_frames: float
@export var turn_speed_deg: float
@export var rise_gravity: float
@export var jump_speed: float
@export var fall_gravity_multiplier: float
@export var double_jump_height_m: float
@export var air_jumps: int
@export var coyote_frames: float
## A jump press this close to landing waits for the ground instead of spending the double jump (D-43).
@export var landing_jump_frames: float
@export var ground_dash_frames: float
@export var ground_dash_distance_m: float
@export var air_dash_frames: float
@export var air_dash_distance_m: float
@export var air_dashes: int
@export_group("Provisional, not in the design documents")
@export var air_acceleration_frames: float
@export var max_fall_speed: float
@export var dash_jump_cancel_frame: float
## Highest ledge that is climbed without jumping.
@export var step_height_m: float
