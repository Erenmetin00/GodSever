class_name ImpactFeedbackData extends Resource
## What a hit looks, sounds and feels like. Hitstop is not here because it changes the simulation.

@export var sound: StringName
@export var spark_scale: float = 1.0
@export var spark_color: Color = Color.WHITE
## Degrees: x = up, y = to the right.
@export var camera_kick_deg: Vector2 = Vector2.ZERO
## Share of the field of view, 0.04 = 4 % closer.
@export var camera_zoom: float = 0.0
@export_range(0.0, 1.0) var rumble_weak: float = 0.0
@export_range(0.0, 1.0) var rumble_strong: float = 0.0
@export var rumble_frames: float = 0.0
