class_name FightIntentSource extends IntentSource
## Plays presses, holds and movement like a device would and can record and replay every tick exactly.
## Presses reach the buffer in the next sample(), after aging, as in PlayerInput.

const OP_PRESS: int = 0
const OP_RELEASE: int = 1

## Wanted movement in the world, length 0..1. The view always looks along -Z.
var move_world: Vector3 = Vector3.ZERO
## Locked target and the actor that looks at it.
var lock_target: Node3D
var lock_origin: Node3D
## Soft target, as PlayerIntent.aim_direction.
var aim_world: Vector3 = Vector3.ZERO
## One entry per tick: [move, lock direction, operations, aim direction].
var recording: Array[Array] = []

var _operations: Array[Array] = []
var _held: Array[StringName] = []
var _replay: Array[Array] = []
var _replay_index: int = -1


## Down and up within one tick, as a fast click arrives.
func tap(action: StringName, direction: BufferedInput.Direction = BufferedInput.Direction.NEUTRAL) -> void:
	hold(action, direction)
	release(action)


func hold(action: StringName, direction: BufferedInput.Direction = BufferedInput.Direction.NEUTRAL) -> void:
	_operations.append([OP_PRESS, action, direction])


func release(action: StringName) -> void:
	_operations.append([OP_RELEASE, action])


## From now on only the recording counts.
func replay(ticks: Array[Array]) -> void:
	_replay = ticks
	_replay_index = 0


func sample() -> PlayerIntent:
	buffer.advance(CombatClock.frames_per_tick())
	var entry: Array = _next_entry()
	for operation: Array in entry[2]:
		_apply(operation)
	var intent := PlayerIntent.new()
	intent.move = entry[0]
	intent.lock_direction = entry[1]
	intent.aim_direction = entry[3]
	intent.dash_held = InputActions.DASH in _held
	intent.jump_held = InputActions.JUMP in _held
	return intent


func _next_entry() -> Array:
	if _replay_index >= 0:
		_replay_index += 1
		return _replay[_replay_index - 1] if _replay_index <= _replay.size() else [Vector2.ZERO, Vector3.ZERO, [], Vector3.ZERO]
	var entry: Array = [Vector2(move_world.x, -move_world.z), _lock_direction(), _operations, aim_world]
	recording.append(entry)
	_operations = []
	return entry


func _lock_direction() -> Vector3:
	if not is_instance_valid(lock_target) or not is_instance_valid(lock_origin):
		return Vector3.ZERO
	var way: Vector3 = lock_target.global_position - lock_origin.global_position
	way.y = 0.0
	return way.normalized()


func _apply(operation: Array) -> void:
	var action: StringName = operation[1]
	if operation[0] == OP_PRESS:
		buffer.push(action, operation[2] as BufferedInput.Direction)
		_held.append(action)
	else:
		buffer.release(action)
		_held.erase(action)
