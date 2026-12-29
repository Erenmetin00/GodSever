class_name KaelViewConfig extends Resource
## How clips follow each other. Frames are authored frames, scenes/characters/kael_view_config.tres.

## Longest blend into an attack. Not longer than WeaponView.blend_in_frames.
@export var attack_blend_frames: float
## Dash, guard, reactions: they answer something, so they come quickly.
@export var clip_blend_frames: float
## Back to standing, running or falling.
@export var locomotion_blend_frames: float
## How fast the run cycle follows the speed, metres per second and frame.
@export var speed_change: float
## Slower than this counts as standing.
@export var still_speed: float
@export var flinch_frames: float
## Share of a flinch for a contact without a reaction: guard, armour.
@export var jolt_strength: float
