class_name BufferedInput extends RefCounted
## One stored press. Directions follow Combat Design 3: only Toward and Back exist.

enum Direction { NEUTRAL, TOWARD, BACK }

var action: StringName
var direction: Direction = Direction.NEUTRAL
## Real frames since the press.
var age_frames: float = 0.0
## Window in frames; hitstop may extend it.
var window_frames: float = 0.0
var held: bool = true
var held_frames: float = 0.0
