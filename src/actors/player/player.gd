class_name Player extends CombatActor
## Wires intent, state machine, motor and combat components. Order within a tick: CombatDirector, Contracts of the plan.

signal jumped(is_air_jump: bool)
signal landed
signal dash_started(is_air_dash: bool)
signal dash_ended
signal state_changed(previous: StringName, current: StringName)
## Guard went up or down. The recovery after letting go is not part of it.
signal guard_started
signal guard_ended
signal reaction_started(reaction: HitData.Reaction, frames: float)
signal reaction_ended
## A dash out of a knockdown; dash_started follows.
signal tech_rolled
signal revived
## Heavy is held long enough to charge. Level 1 is reported right after it.
signal charge_started
signal charge_level_reached(level: int)
## Released = the charged attack begins, otherwise the charge is lost.
signal charge_ended(is_released: bool)
## A plunge hits the ground; its last hit group follows.
signal plunge_landed
signal sever_started(victim: CombatActor)
signal sever_ended(is_completed: bool)

const STATE_GROUNDED := &"grounded"
const STATE_AIRBORNE := &"airborne"
const STATE_DASH := &"dash"
const STATE_ATTACK := &"attack"
const STATE_GUARD := &"guard"
const STATE_REACTION := &"reaction"
const STATE_DEAD := &"dead"
const STATE_CHARGE := &"charge"
const STATE_SEVER := &"sever"

@export var config: MovementConfig
@export var combat_config: PlayerCombatConfig
## Null = no attacks.
@export var weapon: WeaponData
## Set before adding to the tree in tests; otherwise a child IntentSource is used.
@export var intent_source: IntentSource

var dash_chain := DashChain.new()

var _states: PlayerStates
var _actions: PlayerActions
var _air := AirBudget.new()
var _intent := PlayerIntent.new()
var _in_air: bool = false
var _was_frozen: bool = false
var _sprinting: bool = false
## The world is only known once physics runs, so the first tick decides between ground and air.
var _ground_unknown: bool = true


func _ready() -> void:
	super()
	motor.setup(self, config)
	if intent_source == null:
		for child: Node in get_children():
			if child is IntentSource:
				intent_source = child
	_states = PlayerStates.new(self)
	_actions = PlayerActions.new(self, _states, _air)


## A victim must not stay bound to somebody who is gone.
func _exit_tree() -> void:
	if _states != null:
		_states.sever.abort()


func tick_clock() -> void:
	_was_frozen = clock.is_in_hitstop()
	super()


func decide() -> void:
	var has_source: bool = is_instance_valid(intent_source)
	_intent = intent_source.sample() if has_source else PlayerIntent.new()
	if _was_frozen and has_source:
		# Buffers age in real time; the extension keeps hitstop from eating a press (Combat Design 5.1).
		intent_source.buffer.extend_windows(CombatClock.frames_per_tick())
	if local_frames <= 0.0:
		return
	if _ground_unknown:
		_find_ground()
	dash_chain.advance(local_frames)
	_states.current.decide()
	if _states.current.is_finished():
		_leave_finished_state()
	_sprinting = _sprinting and _intent.dash_held and not _intent.move.is_zero_approx()
	if has_source:
		_actions.resolve(intent_source.buffer, _intent)


func move() -> void:
	if local_frames <= 0.0:
		return
	if _in_air:
		_air.age_coyote(local_frames)
	defense.advance(local_frames)
	_states.current.move(_intent, local_frames)
	_actions.advance(local_frames)
	_update_contact()


func fill_request(request: HitRequest) -> void:
	if current_state() != STATE_ATTACK:
		return
	request.charge_mult *= _states.attack.charge_mult()
	if _states.attack.is_riposte():
		request.stagger_mult *= defense.config.riposte_stagger_mult


func on_hit_dealt(event: HitEvent) -> void:
	if current_state() == STATE_ATTACK:
		_states.attack.note_hit(event)
	super(event)


func on_hit_received(event: HitEvent) -> void:
	match event.result.outcome:
		HitResult.Outcome.PERFECT_DODGE:
			dash_chain.clear()
		HitResult.Outcome.PERFECT_PARRY, HitResult.Outcome.GUARDED, HitResult.Outcome.GUARD_BROKEN:
			motor.turn_to(event.attacker.global_position - global_position)
			if current_state() == STATE_GUARD:
				_states.guard.note_contact(event.result.outcome)
	super(event)


func is_solid() -> bool:
	return super() and current_state() != STATE_DASH


func current_state() -> StringName:
	return _states.current.id() if _states != null else STATE_GROUNDED


func locomotion_state() -> StringName:
	return STATE_GROUNDED if motor.grounded else STATE_AIRBORNE


## 1-based authored frame of the running dash, 0 when not dashing.
func dash_frame() -> int:
	return _states.dash.frame() if current_state() == STATE_DASH else 0


## False for a chained dash without i-frames; its trail is dimmed.
func dash_has_iframes() -> bool:
	return current_state() == STATE_DASH and _states.dash.has_iframes()


## Reaction that currently binds Kael, NONE when he is free.
func current_reaction() -> HitData.Reaction:
	return _states.reaction.reaction() if current_state() == STATE_REACTION else HitData.Reaction.NONE


## 1-based level of the held or carried charge, 0 without one.
func charge_level() -> int:
	return _actions.charge.level()


## 0..1; at 1 a held charge releases by itself.
func charge_progress() -> float:
	return _actions.charge.progress()


## The reached level outlasts a dash or a jump and does not grow meanwhile.
func is_charge_carried() -> bool:
	return _actions.charge.phase == ChargeHold.Phase.CARRIED


## 1-based authored frame of the running Sever, 0 without one.
func sever_frame() -> int:
	return _states.sever.frame() if current_state() == STATE_SEVER else 0


## Yaw of the picture the player sees, radians. Enemies outside of it start no attack (plan, I-30).
func view_yaw() -> float:
	return _intent.picture_yaw()


func is_sprinting() -> bool:
	return _sprinting


## Moves without interpolation smear and clears motion state. Only position and yaw are used; the body stays upright.
func teleport(to: Transform3D) -> void:
	var kept_yaw: float = view_yaw()
	_intent = PlayerIntent.new()
	_intent.view_yaw = kept_yaw
	_states.sever.abort()
	_actions.reset()
	if not is_dead():
		change_state(STATE_GROUNDED)
	motor.stop()
	_sprinting = false
	_in_air = false
	_ground_unknown = true
	global_transform = Transform3D(Basis(Vector3.UP, to.basis.get_euler().y), to.origin)
	reset_physics_interpolation()


## Full health at a new place, nothing left over from before.
func revive(at: Transform3D) -> void:
	health.refill()
	clock.reset()
	defense.reset()
	dash_chain.clear()
	if is_instance_valid(intent_source):
		intent_source.buffer.clear()
	teleport(at)
	revived.emit()


func top_speed() -> float:
	return config.sprint_speed if _sprinting else config.run_speed


func has_jump() -> bool:
	return has_ground_jump() or (_air.jumps > 0 and not _air.keeps_jump_for_ground(self))


func has_dash() -> bool:
	return motor.grounded or _air.dashes > 0


func has_ground_jump() -> bool:
	return motor.grounded or _air.has_coyote()


func stop_sprint() -> void:
	_sprinting = false


## The jump speed is already set; the body leaves the ground with the next move.
func note_jump(is_air_jump: bool) -> void:
	_in_air = true
	jumped.emit(is_air_jump)


func _leave_finished_state() -> void:
	if current_state() == STATE_DASH:
		try_sprint()
	runner.finish_if_complete()
	change_state(locomotion_state())


## Holding dash when a ground dash ends starts the sprint.
func try_sprint() -> void:
	_sprinting = not _states.dash.is_air_dash and _intent.dash_held and not _intent.move.is_zero_approx()


func _find_ground() -> void:
	_ground_unknown = false
	motor.probe_ground()
	_air.refill(config)
	_in_air = not motor.grounded
	if _in_air:
		_air.end_coyote()
		if current_state() == STATE_GROUNDED:
			change_state(STATE_AIRBORNE)


func _update_contact() -> void:
	var has_landed: bool = _in_air and motor.grounded
	_in_air = not motor.grounded
	if motor.grounded:
		_air.refill(config)
	var next: StringName = _states.current.after_contact()
	if next != current_state():
		runner.interrupt()
		change_state(next)
	if has_landed:
		landed.emit()


func change_state(next: StringName, restart: bool = false) -> void:
	if next != current_state() or restart:
		_actions.note_state(next)
	_states.change(next, _intent, restart)


func _react(event: HitEvent) -> void:
	if current_state() == STATE_REACTION and _states.reaction.outlasts(event.result):
		return
	_sprinting = false
	_states.reaction.prepare(event)
	change_state(STATE_REACTION, true)


func _die(_event: HitEvent) -> void:
	_sprinting = false
	change_state(STATE_DEAD)
