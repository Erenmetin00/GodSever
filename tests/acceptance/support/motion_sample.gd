class_name MotionSample extends RefCounted
## What is publicly visible of a player at the end of one physics tick.

var position: Vector3
var velocity: Vector3
var forward: Vector3
var on_floor: bool
var state: StringName
var dash_frame: int


static func take(body: CharacterBody3D) -> MotionSample:
	var sample := MotionSample.new()
	sample.position = body.global_position
	sample.velocity = body.velocity
	sample.forward = -body.global_basis.z
	sample.on_floor = body.is_on_floor()
	sample.state = body.call(&"current_state")
	sample.dash_frame = body.call(&"dash_frame")
	return sample


## Exact text, not rounded: determinism is compared bit by bit.
func fingerprint() -> String:
	return var_to_bytes([position, velocity, forward, on_floor, state, dash_frame]).hex_encode()
