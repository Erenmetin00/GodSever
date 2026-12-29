class_name InputBuffer extends RefCounted
## Stores presses until an action may use them. Contract: Combat Design 5.1, 5.2.
##
## One slot per family: a new press replaces the older one of its own family, never of another.
## Ages count real frames, so slows and hitstop of the actor do not eat inputs.
## The owner calls advance() once per tick and pushes the new presses afterwards. A press therefore
## has age 0 in the tick it arrives and is usable while its age is at most its window.

## The signals mirror every call that changes what the devices delivered; InputRecorder listens to them.
signal pushed(action: StringName, direction: BufferedInput.Direction)
signal released(action: StringName)
signal advanced(frames: float)

enum Family { ATTACK, DEFENCE, MOVEMENT, DIVINE, SWITCH }

const MAX_EXTRA_WINDOW_FRAMES: float = 6.0
## Ages are sums of fractions such as 60/144; without a tolerance the last frame could be lost to rounding.
const EPSILON: float = 0.001

const FAMILIES: Dictionary[StringName, Family] = {
	InputActions.LIGHT: Family.ATTACK,
	InputActions.HEAVY: Family.ATTACK,
	InputActions.WEAPON_ART: Family.ATTACK,
	InputActions.DASH: Family.DEFENCE,
	InputActions.GUARD: Family.DEFENCE,
	InputActions.JUMP: Family.MOVEMENT,
	InputActions.SALVE: Family.MOVEMENT,
	InputActions.ESSENCE_1: Family.DIVINE,
	InputActions.ESSENCE_2: Family.DIVINE,
	InputActions.ESSENCE_3: Family.DIVINE,
	InputActions.SEVER: Family.DIVINE,
	InputActions.CURSE_RELEASE: Family.DIVINE,
	InputActions.WEAPON_NEXT: Family.SWITCH,
	InputActions.WEAPON_1: Family.SWITCH,
	InputActions.WEAPON_2: Family.SWITCH,
	InputActions.WEAPON_3: Family.SWITCH,
}
const FAMILY_WINDOWS: Dictionary[Family, float] = {
	Family.ATTACK: 10.0,
	Family.DEFENCE: 8.0,
	Family.MOVEMENT: 8.0,
	Family.DIVINE: 10.0,
	Family.SWITCH: 12.0,
}
const GUARD_WINDOW: float = 6.0
## Weapon switching is a state change, not an action, so it comes after everything else.
const PRIORITIES: Dictionary[StringName, int] = {
	InputActions.SEVER: 80,
	InputActions.CURSE_RELEASE: 70,
	InputActions.DASH: 60,
	InputActions.GUARD: 50,
	InputActions.JUMP: 40,
	InputActions.SALVE: 35,
	InputActions.ESSENCE_1: 30,
	InputActions.ESSENCE_2: 30,
	InputActions.ESSENCE_3: 30,
	InputActions.WEAPON_ART: 25,
	InputActions.LIGHT: 20,
	InputActions.HEAVY: 20,
}

## Accessibility: lengthens every window of later presses, 0 to 6 frames.
var extra_window_frames: float = 0.0:
	set(value):
		extra_window_frames = clampf(value, 0.0, MAX_EXTRA_WINDOW_FRAMES)

## Oldest first.
var _entries: Array[BufferedInput] = []
## Latest press of every action that is still held. Outlives consume() and expiry, so a charge can read it.
var _held: Dictionary[StringName, BufferedInput] = {}
var _hitstop_left: float = 0.0


static func is_bufferable(action: StringName) -> bool:
	return FAMILIES.has(action)


static func priority_of(action: StringName) -> int:
	return PRIORITIES.get(action, 0)


## Without the accessibility extension.
static func window_of(action: StringName) -> float:
	if action == InputActions.GUARD:
		return GUARD_WINDOW
	return FAMILY_WINDOWS[FAMILIES[action]]


## Actions without a family (lock on, movement) are ignored.
func push(action: StringName, direction: BufferedInput.Direction = BufferedInput.Direction.NEUTRAL) -> void:
	if not is_bufferable(action):
		return
	_end_hold(action)
	var entry := BufferedInput.new()
	entry.action = action
	entry.direction = direction
	entry.window_frames = window_of(action) + extra_window_frames + _hitstop_left
	var family: Family = FAMILIES[action]
	_entries = _entries.filter(func(e: BufferedInput) -> bool: return FAMILIES[e.action] != family)
	_entries.append(entry)
	_held[action] = entry
	pushed.emit(action, direction)


func release(action: StringName) -> void:
	if _held.has(action):
		_end_hold(action)
		released.emit(action)


## Ages entries in real frames and drops expired ones.
func advance(frames: float) -> void:
	_hitstop_left = maxf(_hitstop_left - frames, 0.0)
	for entry: BufferedInput in _entries:
		entry.age_frames += frames
	for entry: BufferedInput in _held.values():
		entry.held_frames += frames
	_entries = _entries.filter(
		func(e: BufferedInput) -> bool: return e.age_frames <= e.window_frames + EPSILON
	)
	advanced.emit(frames)


## Lengthens every stored window, used for hitstop. Presses that arrive while the hitstop runs get
## what is left of it. Pass only the added frames when a longer hitstop replaces a running one.
func extend_windows(frames: float) -> void:
	_hitstop_left += frames
	for entry: BufferedInput in _entries:
		entry.window_frames += frames


## Removes and returns the highest-priority entry whose action is legal; ties go to the newest. Null if none.
func consume(legal_actions: Array[StringName]) -> BufferedInput:
	var best: BufferedInput = null
	for entry: BufferedInput in _entries:
		if entry.action not in legal_actions:
			continue
		if best == null or priority_of(entry.action) >= priority_of(best.action):
			best = entry
	_entries.erase(best)
	return best


## Real frames for which a stored press of `action` can still be used, -1 when there is none.
func frames_left(action: StringName) -> float:
	for entry: BufferedInput in _entries:
		if entry.action == action:
			return entry.window_frames - entry.age_frames
	return -1.0


func has(action: StringName) -> bool:
	return _entries.any(func(e: BufferedInput) -> bool: return e.action == action)


func is_held(action: StringName) -> bool:
	return _held.has(action)


## Frames since the press of a held action, 0 when it is not held.
func held_frames(action: StringName) -> float:
	return _held[action].held_frames if _held.has(action) else 0.0


func held_actions() -> Array[StringName]:
	return _held.keys()


func entries() -> Array[BufferedInput]:
	return _entries.duplicate()


## Forgets stored presses. Holds stay, because the button is still physically down.
func clear() -> void:
	_entries.clear()


## Back to the state of a new buffer, apart from the accessibility setting.
func reset() -> void:
	clear()
	_hitstop_left = 0.0
	for action: StringName in _held.keys():
		_end_hold(action)


func _end_hold(action: StringName) -> void:
	if _held.has(action):
		_held[action].held = false
		_held.erase(action)
