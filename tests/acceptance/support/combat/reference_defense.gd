class_name ReferenceDefense extends DefenseComponent
## Defence timers written from the design, to prove the tests. The game never uses it.

const EPSILON: float = 0.001
const NEVER: float = -1000.0

## Planted mistakes: frames added to the length of the immunity and of the Riposte.
var immunity_error: float = 0.0
var riposte_error: float = 0.0
var forgets_failed_parry: bool = false
## Frames that every window comes too early.
static var window_error: int = 0

var _dodge: DefenceState.Dodge = DefenceState.Dodge.NONE
var _dodge_time: float = 0.0
var _guard_time: float = -1.0
var _narrowed: bool = false
var _since_failed: float = 1000.0
var _riposte: float = 0.0
var _immune: float = NEVER
var _armour: HitData.Reaction = HitData.Reaction.NONE
var _hit_ages: Array[float] = []


func begin_dodge(is_air: bool, has_iframes: bool) -> void:
	_dodge_time = 0.0
	_dodge = DefenceState.Dodge.NONE
	if has_iframes:
		_dodge = DefenceState.Dodge.AIR if is_air else DefenceState.Dodge.GROUND


func end_dodge() -> void:
	_dodge = DefenceState.Dodge.NONE


func begin_guard() -> void:
	_narrowed = _since_failed < config.parry_retry_frames + EPSILON and not forgets_failed_parry
	_guard_time = 0.0


func end_guard() -> void:
	if _guard_time >= 0.0:
		_since_failed = 0.0
	_guard_time = -1.0


func advance(frames: float) -> void:
	_dodge_time += frames
	_since_failed += frames
	if _guard_time >= 0.0:
		_guard_time += frames
	_riposte = maxf(_riposte - frames, 0.0)
	_immune -= frames
	for i: int in _hit_ages.size():
		_hit_ages[i] += frames
	_hit_ages = _hit_ages.filter(func(age: float) -> bool: return age <= config.immunity_window_frames + EPSILON)


func set_armour(armour: HitData.Reaction) -> void:
	_armour = armour


func note_result(result: HitResult) -> void:
	match result.outcome:
		HitResult.Outcome.PERFECT_DODGE, HitResult.Outcome.PERFECT_PARRY:
			_riposte = config.riposte_frames + riposte_error
			if result.outcome == HitResult.Outcome.PERFECT_PARRY:
				_guard_time = -1.0
				_since_failed = 1000.0
		HitResult.Outcome.HIT:
			_hit_ages.append(0.0)
			if _hit_ages.size() >= config.immunity_hits:
				_immune = config.immunity_frames + immunity_error
				_hit_ages.clear()


func has_riposte() -> bool:
	return _riposte > EPSILON


func consume_riposte() -> void:
	_riposte = 0.0


func snapshot() -> DefenceState:
	var state := DefenceState.new()
	state.dodge = _dodge
	state.dodge_frame = ceili(_dodge_time - EPSILON) + window_error if _dodge != DefenceState.Dodge.NONE else 0
	state.guard_frame = ceili(_guard_time - EPSILON) + window_error if _guard_time > 0.0 else 0
	state.is_parry_narrowed = _narrowed
	# Hits resolve after advance(), so 0 left still is the last of the 30 frames.
	state.is_immune = _immune > -EPSILON
	state.armour = _armour
	return state


func reset() -> void:
	_dodge = DefenceState.Dodge.NONE
	_guard_time = -1.0
	_since_failed = 1000.0
	_riposte = 0.0
	_immune = NEVER
	_armour = HitData.Reaction.NONE
	_hit_ages.clear()
