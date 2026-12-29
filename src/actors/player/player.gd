class_name Player extends CharacterBody3D
## STUB, owner: movement agent. Wires clock, intent source, state machine and motor.

signal jumped(is_air_jump: bool)
signal landed
signal dash_started(is_air_dash: bool)
signal dash_ended
signal state_changed(previous: StringName, current: StringName)

const STATE_GROUNDED := &"grounded"
const STATE_AIRBORNE := &"airborne"
const STATE_DASH := &"dash"

@export var config: MovementConfig
## Set before adding to the tree in tests; otherwise a child IntentSource is used.
@export var intent_source: IntentSource

var clock: CombatClock


func current_state() -> StringName:
	return STATE_GROUNDED


## 1-based authored frame of the running dash, 0 when not dashing.
func dash_frame() -> int:
	return 0


func is_sprinting() -> bool:
	return false


## Moves without interpolation smear and clears motion state.
func teleport(_to: Transform3D) -> void:
	pass
