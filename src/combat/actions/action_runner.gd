class_name ActionRunner extends Node
## Runs one ActionData and says what may interrupt it. Knows nothing about input or movement.
##
## `elapsed` is the number of authored frames already played; the coming tick plays the frame after them.
## An action requested before advance() in a tick is therefore on frame 1 at the end of that tick.
##
## A plunge stops before its last hit group until land() reports the ground (plan, I-22).

signal action_started(action: ActionData)
signal phase_changed(phase: Phase)
signal action_finished(action: ActionData, reason: Finish)

enum Phase { NONE, STARTUP, ACTIVE, RECOVERY }
enum Finish { COMPLETED, CANCELLED, INTERRUPTED }
## What wants to interrupt. ART stands for essences and weapon arts (Phases 3 and 4).
enum Cancel { DASH, GUARD, JUMP, ATTACK, ART }

## Combat Design 5.3.
const FIRM_LOCK_BEFORE_ACTIVE: int = 4
const FINISHER_LOCK_AFTER_ACTIVE: int = 8
## Absorbs rounding when frames are summed from fractions of a tick.
const EPSILON: float = 0.001

var action: ActionData
var elapsed: float = 0.0
## Value of `elapsed` before the last advance(); hits are swept between the two.
var previous_elapsed: float = 0.0

var _phase: Phase = Phase.NONE
var _has_connected: bool = false
var _has_landed: bool = false
var _is_waiting: bool = false


func is_running() -> bool:
	return action != null


func phase() -> Phase:
	return _phase


## Frame that was played last, 1-based; 0 when nothing runs.
func frame() -> int:
	return maxi(ceili(elapsed - EPSILON), 1) if is_running() else 0


func has_connected() -> bool:
	return _has_connected


## Call for every contact that counts for cancels (HitResult.is_contact).
func mark_connected() -> void:
	_has_connected = is_running()


## Starts an action if the running one allows it. `skip_frames` leaves out the first part of the startup (Riposte).
func request(next: ActionData, skip_frames: int = 0, kind: Cancel = Cancel.ATTACK) -> bool:
	if next == null or not can_cancel(kind):
		return false
	if is_running():
		_finish(Finish.CANCELLED)
	action = next
	elapsed = clampf(skip_frames, 0.0, next.startup_frames - 1.0)
	previous_elapsed = elapsed
	_has_connected = false
	_has_landed = false
	_is_waiting = false
	action_started.emit(action)
	_set_phase(Phase.STARTUP)
	return true


## Plays `frames` authored frames. The action stays available in the tick that plays its last frame.
func advance(frames: float) -> void:
	if not is_running():
		return
	if action.is_plunge:
		_advance_plunge(frames)
	else:
		previous_elapsed = elapsed
		elapsed = minf(elapsed + frames, action.total_frames())
	_set_phase(_phase_of(frame()))


## A plunge has reached the ground: the next advance() goes on with its last hit group. Others ignore it.
func land() -> void:
	_has_landed = is_running()


func has_landed() -> bool:
	return _has_landed


## True while a plunge falls longer than its data lasts. The same frames are then swept again and again, so whoever
## is met on the way down is still hit, once per hit group as always.
func is_waiting_for_ground() -> bool:
	return _is_waiting


func is_complete() -> bool:
	return is_running() and elapsed >= action.total_frames() - EPSILON


## Ends a complete action. Call at the start of a tick, before new requests.
func finish_if_complete() -> bool:
	if not is_complete():
		return false
	_finish(Finish.COMPLETED)
	return true


## Ends the action because something else took over; `can_cancel` must have been asked before.
func cancel() -> void:
	if is_running():
		_finish(Finish.CANCELLED)


## Ends the action whatever its state: hit reactions, death, landing.
func interrupt() -> void:
	if is_running():
		_finish(Finish.INTERRUPTED)


## Whether `kind` may take over in the coming tick.
func can_cancel(kind: Cancel) -> bool:
	if not is_running() or is_complete():
		return true
	var next: int = floori(elapsed + EPSILON) + 1
	# A hit must be thrown to be cancelled.
	if next > action.startup_frames and next <= action.last_active_frame():
		return false
	match kind:
		Cancel.DASH, Cancel.GUARD:
			return _can_defend(next)
		Cancel.JUMP:
			return _can_jump(next)
		Cancel.ART:
			return _from_cancel_frame(next) or (action.is_finisher() and _is_commit() and _after_lock(next))
	return _from_cancel_frame(next)


func _advance_plunge(frames: float) -> void:
	var landing: float = _landing_elapsed()
	if _has_landed and elapsed >= action.startup_frames - EPSILON:
		elapsed = maxf(elapsed, landing)
	var limit: float = float(action.total_frames()) if _has_landed else landing
	_is_waiting = not _has_landed and elapsed + frames > limit + EPSILON
	previous_elapsed = elapsed
	elapsed = minf(elapsed + frames, limit)
	if _is_waiting:
		previous_elapsed = maxf(elapsed - frames, 0.0)


## Frames played before the last hit group begins. At least one Active frame, so that nothing can cancel the fall.
func _landing_elapsed() -> float:
	var first: int = action.last_active_frame()
	for hit: HitData in action.hits:
		if hit.group == action.hits[-1].group:
			first = mini(first, hit.first_frame)
	return maxf(first - 1.0, action.startup_frames + 1.0)


func _can_defend(next: int) -> bool:
	match action.commitment:
		ActionData.Commitment.FREE:
			return true
		ActionData.Commitment.FIRM:
			if next <= action.startup_frames - FIRM_LOCK_BEFORE_ACTIVE:
				return true
			return _after_lock(next) if action.is_finisher() else _from_cancel_frame(next)
	return _after_lock(next)


func _can_jump(next: int) -> bool:
	match action.commitment:
		ActionData.Commitment.FREE:
			return _from_cancel_frame(next)
		ActionData.Commitment.FIRM:
			return _has_connected and (action.is_launcher() or _from_cancel_frame(next))
	return false


func _is_commit() -> bool:
	return action.commitment == ActionData.Commitment.COMMIT


func _from_cancel_frame(next: int) -> bool:
	return not action.is_finisher() and next >= action.cancel_frame


## "8f after Active": the 8 frames themselves are still locked.
func _after_lock(next: int) -> bool:
	return next > action.last_active_frame() + FINISHER_LOCK_AFTER_ACTIVE


func _phase_of(played: int) -> Phase:
	if played <= action.startup_frames:
		return Phase.STARTUP
	return Phase.ACTIVE if played <= action.last_active_frame() else Phase.RECOVERY


func _set_phase(next: Phase) -> void:
	if next != _phase:
		_phase = next
		phase_changed.emit(next)


func _finish(reason: Finish) -> void:
	var ended: ActionData = action
	action = null
	elapsed = 0.0
	previous_elapsed = 0.0
	_set_phase(Phase.NONE)
	action_finished.emit(ended, reason)
