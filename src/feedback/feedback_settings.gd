class_name FeedbackSettings extends Resource
## Accessibility shares, 0..1 each. 0 means that nothing of the kind happens.
## Create one with new(); a loaded resource would be shared and must not change at runtime.

@export_range(0.0, 1.0) var camera_motion: float = 1.0
## Only stored here. It changes the simulation, so the room hands it to CombatContext.hitstop_scale.
@export_range(0.0, 1.0) var hitstop: float = 1.0
@export_range(0.0, 1.0) var flashes: float = 1.0
@export_range(0.0, 1.0) var rumble: float = 1.0
@export_range(0.0, 1.0) var sound: float = 1.0
