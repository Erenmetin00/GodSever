class_name KaelLocomotion extends RefCounted
## The small state machine below every other clip: on the ground, rising, falling, landing. Pure choice of the next
## state; the blends between them are transitions of the AnimationTree.

const MOVE := &"move"
const RISE := &"rise"
const FALL := &"fall"
const LAND := &"land"


static func choose(current: StringName, is_grounded: bool, vertical_speed: float, is_moving: bool,
		has_landed: bool) -> StringName:
	if not is_grounded:
		return RISE if vertical_speed > 0.0 else FALL
	if is_moving:
		return MOVE
	# The tree leaves LAND by itself when the clip is over; nothing depends on when that is.
	return LAND if has_landed or current == LAND else MOVE
