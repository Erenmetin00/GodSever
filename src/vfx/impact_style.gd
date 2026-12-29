class_name ImpactStyle extends Resource
## Look of one kind of impact. Weight comes from fewer, longer and slower elements, not from more of them.

## SLASH lies along the weapon's motion, then come guard, parry, perfect dodge, charge level and Sever. Order as in
## the shader.
enum Core { NONE, SLASH, SHIELD_EDGE, STAR_RING, RING, LATCH, CUT_RING }

@export_group("Impact, brightest part")
@export var core: Core = Core.SLASH
## Length along the motion and thickness across it.
@export var core_size_m: Vector2
@export var core_frames: float
## White flash on the body that was hit, 0..1.
@export_range(0.0, 1.0) var body_flash: float
@export_group("Residue: streaks")
@export var streaks: int
@export var streak_length_m: float
@export var streak_width_m: float
@export var reach_m: float
@export var spread_deg: float
@export var fall_m: float
@export var streak_frames: float
@export_group("Residue: ground dust")
## 0 = none. Only when the target stands on the ground.
@export var dust_radius_m: float
@export var dust_frames: float
