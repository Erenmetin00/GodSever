class_name EnemySenses extends RefCounted
## What an enemy may know when it decides: only what a spectator could see.

var has_target: bool = false
var distance_m: float = INF
## Between the own facing and the target, 0..180.
var angle_deg: float = 0.0
var distance_to_home_m: float = 0.0
