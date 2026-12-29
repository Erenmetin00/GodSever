class_name CrowdPlayerSource extends IntentSource
## Fights the nearest enemy with a fixed rhythm: strings, heavies, launchers, dashes and guards.
## Lives here because benchmark builds contain no other test folder.

## Frames until the next press, press, direction. The loop lasts about 6 s.
const RHYTHM: Array[Array] = [
	[10, InputActions.LIGHT, BufferedInput.Direction.NEUTRAL], [22, InputActions.LIGHT, BufferedInput.Direction.NEUTRAL],
	[22, InputActions.LIGHT, BufferedInput.Direction.NEUTRAL], [24, InputActions.LIGHT, BufferedInput.Direction.NEUTRAL],
	[40, InputActions.DASH, BufferedInput.Direction.NEUTRAL], [8, InputActions.LIGHT, BufferedInput.Direction.NEUTRAL],
	[40, InputActions.HEAVY, BufferedInput.Direction.BACK], [24, InputActions.JUMP, BufferedInput.Direction.NEUTRAL],
	[8, InputActions.LIGHT, BufferedInput.Direction.NEUTRAL], [18, InputActions.LIGHT, BufferedInput.Direction.NEUTRAL],
	[18, InputActions.LIGHT, BufferedInput.Direction.NEUTRAL], [50, InputActions.GUARD, BufferedInput.Direction.NEUTRAL],
	[30, InputActions.HEAVY, BufferedInput.Direction.NEUTRAL], [40, InputActions.DASH, BufferedInput.Direction.NEUTRAL],
]
const HOLD_FRAMES: float = 14.0

var player: CombatActor

var _step: int = 0
var _wait: float = RHYTHM[0][0]
var _held: StringName = &""


func sample() -> PlayerIntent:
	var frames: float = CombatClock.frames_per_tick()
	buffer.advance(frames)
	_wait -= frames
	if _held != &"" and _wait <= RHYTHM[_step][0] - HOLD_FRAMES:
		_let_go()
	if _wait <= 0.0:
		_let_go()
		_held = RHYTHM[_step][1]
		buffer.push(_held, RHYTHM[_step][2] as BufferedInput.Direction)
		_step = (_step + 1) % RHYTHM.size()
		_wait += RHYTHM[_step][0]
	var intent := PlayerIntent.new()
	intent.dash_held = _held == InputActions.DASH
	intent.jump_held = _held == InputActions.JUMP
	intent.lock_direction = _toward_nearest()
	intent.move = Vector2(intent.lock_direction.x, -intent.lock_direction.z)
	return intent


func _let_go() -> void:
	if _held != &"":
		buffer.release(_held)
		_held = &""


func _toward_nearest() -> Vector3:
	if not is_instance_valid(player) or player.context == null:
		return Vector3.ZERO
	var best := Vector3.INF
	for enemy: CombatActor in player.context.opponents_of(player):
		var way: Vector3 = enemy.global_position - player.global_position
		way.y = 0.0
		if way.length_squared() < best.length_squared():
			best = way
	return best.normalized() if best.is_finite() else Vector3.ZERO
