class_name TelegraphConfig extends Resource
## Values live in data/combat/feedback/telegraph_config.tres. Colours: Art Direction 3, shapes: Combat Design 7.4.

@export var colors: Dictionary[HitData.AttackClass, Color]
## Above the feet.
@export var height_m: float
@export var size_m: float
## The symbol appears within this time and stays as long after the first active frame.
@export var fade_in_frames: float
@export var fade_out_frames: float
@export_group("Glint of normal attacks")
@export var glint_size_m: float
@export var glint_frames: float
## The glint is brightest this long before the first active frame.
@export var glint_lead_frames: float
