class_name AirBudget extends RefCounted
## What is left of the actions that ground contact refills: air jumps, air dashes, the
## aerial attack string and the coyote time.

const EPSILON := 0.001

var jumps: int = 0
var dashes: int = 0
## The string starts once per airtime, again after a double jump, so it cannot be used to hover.
var has_attack_string: bool = true

var _coyote_left: float = 0.0


func refill(config: MovementConfig) -> void:
	jumps = config.air_jumps
	dashes = config.air_dashes
	has_attack_string = true
	_coyote_left = config.coyote_frames


func age_coyote(frames: float) -> void:
	_coyote_left = maxf(_coyote_left - frames, 0.0)


func end_coyote() -> void:
	_coyote_left = 0.0


func has_coyote() -> bool:
	return _coyote_left > EPSILON


## A jump press shortly before landing means the jump from the ground (D-43). It only waits while the ground comes
## before the press expires, so it is never lost: without ground it becomes the double jump.
func keeps_jump_for_ground(player: Player) -> bool:
	# A dash hangs in the air; how it falls afterwards is not known yet.
	if not is_instance_valid(player.intent_source) or player.current_state() == Player.STATE_DASH:
		return false
	var left: float = player.intent_source.buffer.frames_left(InputActions.JUMP) * player.clock.current_scale()
	if left <= 0.0:
		return false
	return player.motor.frames_until_landing(minf(player.config.landing_jump_frames, left)) < INF
