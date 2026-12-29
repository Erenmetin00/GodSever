class_name DefenseComponent extends Node
## Keeps the defensive timers of one actor and describes them for the resolver.
##
## Order within a tick: the owner calls advance(local frames) once in its move step, after the begin_/end_ calls of
## the same tick. A dodge or guard begun in this tick is therefore on frame 1 when hits are resolved.
## Timers count upward from their event in authored frames; INF means the event never happened.

## Same rounding as ActionRunner, so a dodge and an attack started together always show the same frame.
const EPSILON: float = ActionRunner.EPSILON

@export var config: DefenseConfig
## Fairness rule 4 (Combat Design 7.5) protects Kael only. Must stay off for enemies, or strings would miss them.
@export var has_hit_immunity: bool = false

var _dodge: DefenceState.Dodge = DefenceState.Dodge.NONE
var _dodge_elapsed: float = 0.0
var _is_guarding: bool = false
var _guard_elapsed: float = 0.0
var _is_parry_narrowed: bool = false
## Whether the running guard has already parried something.
var _has_parried: bool = false
var _since_failed_parry: float = INF
var _since_riposte: float = INF
var _since_immunity: float = INF
## Age of each recent hit, oldest first.
var _hit_ages: Array[float] = []
var _armour: HitData.Reaction = HitData.Reaction.NONE
var _absorb_share: float = 1.0
var _is_invulnerable: bool = false


## Without i-frames (third dash of a chain) the dodge does not exist for the resolver.
func begin_dodge(is_air: bool, has_iframes: bool) -> void:
	_dodge_elapsed = 0.0
	_dodge = DefenceState.Dodge.NONE
	if has_iframes:
		_dodge = DefenceState.Dodge.AIR if is_air else DefenceState.Dodge.GROUND


func end_dodge() -> void:
	_dodge = DefenceState.Dodge.NONE


## Call once per press. Remembers a failed parry, so mashing narrows the next window.
func begin_guard() -> void:
	end_guard()
	_is_parry_narrowed = _since_failed_parry <= config.parry_retry_frames + EPSILON
	_is_guarding = true
	_guard_elapsed = 0.0
	_has_parried = false


## Letting go before the window has closed is a failed parry too.
func end_guard() -> void:
	if _is_guarding and _is_parry_pending():
		_since_failed_parry = 0.0
	_is_guarding = false


func advance(frames: float) -> void:
	_since_failed_parry += frames
	_since_riposte += frames
	_since_immunity += frames
	_age_hits(frames)
	_dodge_elapsed += frames
	if _is_guarding:
		_advance_guard(frames)


## Reactions up to this strength are ignored until the next call.
func set_armour(armour: HitData.Reaction) -> void:
	_armour = armour


## The next hit costs only `share` of its damage and causes no reaction. 1 ends the stance.
func set_absorb(share: float) -> void:
	_absorb_share = share


## For Sever and similar; holds until it is switched off.
func set_invulnerable(value: bool) -> void:
	_is_invulnerable = value


## Updates parry memory, immunity and Riposte after a resolved hit.
func note_result(result: HitResult) -> void:
	if result.was_absorbed:
		_absorb_share = 1.0
	match result.outcome:
		HitResult.Outcome.PERFECT_DODGE:
			_since_riposte = 0.0
		HitResult.Outcome.PERFECT_PARRY:
			_since_riposte = 0.0
			_since_failed_parry = INF
			_has_parried = true
		HitResult.Outcome.GUARD_BROKEN:
			# The stun must not go on guarding.
			end_guard()
			_note_hit()
		HitResult.Outcome.HIT:
			_note_hit()


## True while the next attack may start as a Riposte. Asked before advance(), so frame 30 is the last one.
func has_riposte() -> bool:
	return _since_riposte < config.riposte_frames - EPSILON


func consume_riposte() -> void:
	_since_riposte = INF


func snapshot() -> DefenceState:
	var state := DefenceState.new()
	state.is_immune = _is_invulnerable or _since_immunity <= config.immunity_frames + EPSILON
	state.dodge = _dodge
	state.dodge_frame = _frame_of(_dodge_elapsed) if _dodge != DefenceState.Dodge.NONE else 0
	state.guard_frame = _frame_of(_guard_elapsed) if _is_guarding else 0
	state.is_parry_narrowed = _is_guarding and _is_parry_narrowed
	state.armour = _armour
	state.absorb_share = _absorb_share
	return state


func reset() -> void:
	_dodge = DefenceState.Dodge.NONE
	_dodge_elapsed = 0.0
	_is_guarding = false
	_guard_elapsed = 0.0
	_is_parry_narrowed = false
	_has_parried = false
	_since_failed_parry = INF
	_since_riposte = INF
	_since_immunity = INF
	_hit_ages.clear()
	_armour = HitData.Reaction.NONE
	_absorb_share = 1.0
	_is_invulnerable = false


## Frame that was played last, 1-based, as in ActionRunner.frame().
static func _frame_of(elapsed: float) -> int:
	return maxi(ceili(elapsed - EPSILON), 1)


## The window may still succeed: it has not closed and nothing was parried yet.
func _is_parry_pending() -> bool:
	return not _has_parried and _frame_of(_guard_elapsed) <= _parry_end()


func _parry_end() -> int:
	return HitResolver.parry_window(_is_parry_narrowed, config).y


func _advance_guard(frames: float) -> void:
	var was_pending: bool = _is_parry_pending()
	_guard_elapsed += frames
	if was_pending and not _is_parry_pending():
		_since_failed_parry = _guard_elapsed - _parry_end()


func _age_hits(frames: float) -> void:
	for i: int in _hit_ages.size():
		_hit_ages[i] += frames
	while not _hit_ages.is_empty() and _hit_ages[0] > config.immunity_window_frames + EPSILON:
		_hit_ages.pop_front()


func _note_hit() -> void:
	if not has_hit_immunity:
		return
	_hit_ages.append(0.0)
	if _hit_ages.size() >= config.immunity_hits:
		_hit_ages.clear()
		_since_immunity = 0.0
