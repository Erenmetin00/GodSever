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

const STATE_GROUNDED := &"grounded"
const STATE_AIRBORNE := &"airborne"
const STATE_DASH := &"dash"
const STATE_ATTACK := &"attack"
const STATE_GUARD := &"guard"
const STATE_REACTION := &"reaction"
const STATE_DEAD := &"dead"

@export var config: MovementConfig
@export var combat_config: PlayerCombatConfig
## Null = no attacks.
@export var weapon: WeaponData
## Set before adding to the tree in tests; otherwise a child IntentSource is used.
@export var intent_source: IntentSource

var dash_chain := DashChain.new()

var _states: PlayerStates
var _attacks: AttackSelector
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
	_attacks = AttackSelector.new(self, _air)
	_states = PlayerStates.new(self)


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
		_resolve_press()


func move() -> void:
	if local_frames <= 0.0:
		return
	if _in_air:
		_air.age_coyote(local_frames)
	defense.advance(local_frames)
	_states.current.move(_intent, local_frames)
	_update_contact()


func fill_request(request: HitRequest) -> void:
	if current_state() == STATE_ATTACK and _states.attack.is_riposte():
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


func is_sprinting() -> bool:
	return _sprinting


## Moves without interpolation smear and clears motion state. Only position and yaw are used; the body stays upright.
func teleport(to: Transform3D) -> void:
	_intent = PlayerIntent.new()
	if not is_dead():
		_change_state(STATE_GROUNDED)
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
	return _has_ground_jump() or (_air.jumps > 0 and not _air.keeps_jump_for_ground(self))


func has_dash() -> bool:
	return motor.grounded or _air.dashes > 0


func _has_ground_jump() -> bool:
	return motor.grounded or _air.has_coyote()


## All legal actions go into one call, so the buffer alone decides about priority.
func _resolve_press() -> void:
	var legal: Array[StringName] = _states.current.legal_actions()
	if _states.current.can_attack():
		legal.append_array(_attacks.legal_actions(intent_source.buffer))
	var press: BufferedInput = null if legal.is_empty() else intent_source.buffer.consume(legal)
	if press == null:
		return
	match press.action:
		InputActions.DASH:
			_start_dash()
		InputActions.GUARD:
			_sprinting = false
			_change_state(STATE_GUARD, true)
		InputActions.JUMP:
			_start_jump()
		_:
			_start_attack(press)


func _start_dash() -> void:
	_sprinting = false
	if not motor.grounded:
		_air.dashes -= 1
	if current_state() == STATE_REACTION:
		tech_rolled.emit()
	_change_state(STATE_DASH)


func _start_attack(press: BufferedInput) -> void:
	var action: ActionData = _attacks.select(press)
	var is_riposte: bool = defense.has_riposte()
	# Half the startup rounded up remains (Combat Design 6); the clip starts later instead of playing faster.
	var skipped: int = floori(action.startup_frames * 0.5) if is_riposte else 0
	if not runner.request(action, skipped):
		return
	if is_riposte:
		defense.consume_riposte()
	_sprinting = false
	_attacks.note_started(action)
	_change_state(STATE_ATTACK)
	_states.attack.begin(press, is_riposte)


func _start_jump() -> void:
	var is_air_jump: bool = not _has_ground_jump()
	var launch: HitEvent = _states.attack.successful_launch() if current_state() == STATE_ATTACK else null
	if current_state() == STATE_DASH:
		_try_sprint()
	_change_state(STATE_AIRBORNE)
	if is_air_jump:
		_air.jumps -= 1
		_air.has_attack_string = true
		motor.launch(config.double_jump_height_m)
	elif launch != null and launch.request.hit.launch_height_m > 0.0:
		# Aerial pursuit: this jump, and only this one, reaches the height of the launched enemy.
		motor.launch(launch.request.hit.launch_height_m)
	else:
		motor.jump(config.jump_speed)
	_states.airborne.pursue(launch.defender if launch != null and not is_air_jump else null)
	_in_air = true
	_air.end_coyote()
	jumped.emit(is_air_jump)


func _leave_finished_state() -> void:
	if current_state() == STATE_DASH:
		_try_sprint()
	runner.finish_if_complete()
	_change_state(locomotion_state())


## Holding dash when a ground dash ends starts the sprint.
func _try_sprint() -> void:
	_sprinting = not _states.dash.is_air_dash and _intent.dash_held and not _intent.move.is_zero_approx()


func _find_ground() -> void:
	_ground_unknown = false
	motor.probe_ground()
	_air.refill(config)
	_in_air = not motor.grounded
	if _in_air:
		_air.end_coyote()
		if current_state() == STATE_GROUNDED:
			_change_state(STATE_AIRBORNE)


func _update_contact() -> void:
	var has_landed: bool = _in_air and motor.grounded
	_in_air = not motor.grounded
	if motor.grounded:
		_air.refill(config)
	var next: StringName = _states.current.after_contact()
	if next != current_state():
		runner.interrupt()
		_change_state(next)
	if has_landed:
		landed.emit()


func _change_state(next: StringName, restart: bool = false) -> void:
	_states.change(next, _intent, restart)


func _react(event: HitEvent) -> void:
	if current_state() == STATE_REACTION and _states.reaction.outlasts(event.result):
		return
	_sprinting = false
	_states.reaction.prepare(event)
	_change_state(STATE_REACTION, true)


func _die(_event: HitEvent) -> void:
	_sprinting = false
	_change_state(STATE_DEAD)
