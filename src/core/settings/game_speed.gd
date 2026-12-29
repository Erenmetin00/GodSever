class_name GameSpeed extends RefCounted
## Speed option for accessibility (Game Design 9). CombatClock passes it on to the simulation.


## 1 = normal.
static func set_share(share: float) -> void:
	Engine.time_scale = share
