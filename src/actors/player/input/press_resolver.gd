class_name PressResolver extends RefCounted
## Turns physical edges into actions: divine layer, L3 + R3 chord, several buttons per action.
##
## Chord rule: the buttons form Curse Release if they go down within CHORD_WINDOW_FRAMES of each other. A chord
## button that also has an action of its own (R3 = lock on) waits for that long, or until it is let go, before the
## action fires. So the chord never toggles the lock, and a thumb resting on L3 never turns lock on into an
## expensive Curse Release. The price: gamepad lock on reacts at release, or after at most 6 frames.

class ActionEdge extends RefCounted:
	var action: StringName
	var pressed: bool

const CHORD_WINDOW_FRAMES: float = 6.0
const EPSILON: float = 0.001
const CHORD_KEY: String = "chord"

## Physical button -> actions its press started. The release belongs to them, whatever the layer is by then.
var _active: Dictionary[String, Array] = {}
var _modifiers_down: Dictionary[String, bool] = {}
## Chord button -> frames since its press, while held and not yet part of a chord.
var _chord_ages: Dictionary[String, float] = {}
## Chord button -> its own actions, which still wait.
var _waiting: Dictionary[String, Array] = {}
var _result: Array[ActionEdge] = []


func is_held(action: StringName) -> bool:
	for actions: Array in _active.values():
		if action in actions:
			return true
	return false


## Once per tick with the edges since the last tick, in order.
func process(edges: Array[InputEdge], frames: float) -> Array[ActionEdge]:
	_result = []
	for key: String in _chord_ages:
		_chord_ages[key] += frames
	for i: int in edges.size():
		if edges[i].pressed:
			_press(edges, i)
		else:
			_release(edges[i])
	for key: String in _waiting.keys():
		if _chord_ages[key] >= CHORD_WINDOW_FRAMES - EPSILON:
			_fire_waiting(key)
	return _result


func _press(edges: Array[InputEdge], index: int) -> void:
	var edge: InputEdge = edges[index]
	var key: String = _key(edge)
	if edge.source in InputBindings.sources(InputActions.DIVINE_MODIFIER, InputSource.device_type(edge.source)):
		_modifiers_down[key] = true
	var actions: Array[StringName] = _actions_of(edge.source, _is_layered(edges, index))
	var chord: Array[String] = InputBindings.chord_sources()
	if edge.source in chord and _press_chord_button(edge, chord, actions):
		return
	_start(key, actions)


## True if the press is dealt with: it completed the chord or its own actions wait.
func _press_chord_button(edge: InputEdge, chord: Array[String], actions: Array[StringName]) -> bool:
	var key: String = _key(edge)
	_chord_ages[key] = 0.0
	var together: int = 0
	var stale: bool = false
	for source: String in chord:
		var age: float = _chord_ages.get("%d|%s" % [edge.device, source], INF)
		if age <= CHORD_WINDOW_FRAMES + EPSILON:
			together += 1
		elif age < INF:
			stale = true
	if together == chord.size():
		for source: String in chord:
			var member: String = "%d|%s" % [edge.device, source]
			_waiting.erase(member)
			_chord_ages.erase(member)
			_active[member] = []
		_start(CHORD_KEY, [InputActions.CURSE_RELEASE])
		return true
	if stale:
		return false
	_waiting[key] = actions
	return true


func _release(edge: InputEdge) -> void:
	var key: String = _key(edge)
	_modifiers_down.erase(key)
	if edge.cancelled:
		_waiting.erase(key)
	elif _waiting.has(key):
		_fire_waiting(key)
	_chord_ages.erase(key)
	_stop(key)
	if edge.source in InputBindings.chord_sources():
		_stop(CHORD_KEY)


func _fire_waiting(key: String) -> void:
	var actions: Array[StringName] = _waiting[key]
	_waiting.erase(key)
	_start(key, actions)


## Nobody can press two buttons at exactly the same time, so a modifier that follows within the tick counts too.
func _is_layered(edges: Array[InputEdge], index: int) -> bool:
	if InputSource.device_type(edges[index].source) != InputBindings.DeviceType.GAMEPAD:
		return false
	if not _modifiers_down.is_empty():
		return true
	var modifiers: Array[String] = InputBindings.sources(
		InputActions.DIVINE_MODIFIER, InputBindings.DeviceType.GAMEPAD
	)
	for i: int in range(index + 1, edges.size()):
		if edges[i].pressed and edges[i].source in modifiers:
			return true
	return false


## Buttons without a divine action keep their normal one while the modifier is held.
func _actions_of(source: String, layered: bool) -> Array[StringName]:
	if layered:
		var divine: Array[StringName] = InputBindings.actions_for(source, true)
		if not divine.is_empty():
			return divine
	return InputBindings.actions_for(source, false)


func _start(key: String, actions: Array[StringName]) -> void:
	_active[key] = actions
	for action: StringName in actions:
		_emit(action, true)


func _stop(key: String) -> void:
	var actions: Array = _active.get(key, [])
	_active.erase(key)
	for action: StringName in actions:
		if not is_held(action):
			_emit(action, false)


func _emit(action: StringName, pressed: bool) -> void:
	var edge := ActionEdge.new()
	edge.action = action
	edge.pressed = pressed
	_result.append(edge)


func _key(edge: InputEdge) -> String:
	return "%d|%s" % [edge.device, edge.source]
