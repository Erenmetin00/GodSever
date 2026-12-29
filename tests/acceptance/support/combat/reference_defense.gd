class_name ReferenceDefense extends DefenseComponent
## Defence timers written from the design, to prove the tests. The game never uses it.

const REF_EPSILON: float = 0.001
const NEVER: float = -1000.0

## Planted mistakes: frames added to the length of the immunity and of the Riposte.
var immunity_error: float = 0.0
var riposte_error: float = 0.0
var forgets_failed_parry: bool = false
## Frames that every window comes too early.
static var window_error: int = 0

var _ref_dodge: DefenceState.Dodge = DefenceState.Dodge.NONE
var _dodge_time: float = 0.0
var _guard_time: float = -1.0
var _narrowed: bool = false
var _since_failed: float = 1000.0
var _riposte: float = 0.0
var _immune: float = NEVER
var _ref_armour: HitData.Reaction = HitData.Reaction.NONE
var _ref_hit_ages: Array[float] = []


func begin_dodge(is_air: bool, has_iframes: bool) -> void:
	_dodge_time = 0.0
	_ref_dodge = DefenceState.Dodge.NONE
	if has_iframes:
		_ref_dodge = DefenceState.Dodge.AIR if is_air else DefenceState.Dodge.GROUND


func end_dodge() -> void:
	_ref_dodge = DefenceState.Dodge.NONE


func begin_guard() -> void:
	_narrowed = _since_failed < config.parry_retry_frames + REF_EPSILON and not forgets_failed_parry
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
	for i: int in _ref_hit_ages.size():
		_ref_hit_ages[i] += frames
	_ref_hit_ages = _ref_hit_ages.filter(func(age: float) -> bool: return age <= config.immunity_window_frames + REF_EPSILON)


func set_armour(armour: HitData.Reaction) -> void:
	_ref_armour = armour


func note_result(result: HitResult) -> void:
	match result.outcome:
		HitResult.Outcome.PERFECT_DODGE, HitResult.Outcome.PERFECT_PARRY:
			_riposte = config.riposte_frames + riposte_error
			if result.outcome == HitResult.Outcome.PERFECT_PARRY:
				_guard_time = -1.0
				_since_failed = 1000.0
		HitResult.Outcome.HIT:
			_ref_hit_ages.append(0.0)
			if _ref_hit_ages.size() >= config.immunity_hits:
				_immune = config.immunity_frames + immunity_error
				_ref_hit_ages.clear()


func has_riposte() -> bool:
	return _riposte > REF_EPSILON


func consume_riposte() -> void:
	_riposte = 0.0


func snapshot() -> DefenceState:
	var state := DefenceState.new()
	state.dodge = _ref_dodge
	state.dodge_frame = ceili(_dodge_time - REF_EPSILON) + window_error if _ref_dodge != DefenceState.Dodge.NONE else 0
	state.guard_frame = ceili(_guard_time - REF_EPSILON) + window_error if _guard_time > 0.0 else 0
	state.is_parry_narrowed = _narrowed
	# Hits resolve after advance(), so 0 left still is the last of the 30 frames.
	state.is_immune = _immune > -REF_EPSILON
	state.armour = _ref_armour
	return state


func reset() -> void:
	_ref_dodge = DefenceState.Dodge.NONE
	_guard_time = -1.0
	_since_failed = 1000.0
	_riposte = 0.0
	_immune = NEVER
	_ref_armour = HitData.Reaction.NONE
	_ref_hit_ages.clear()
