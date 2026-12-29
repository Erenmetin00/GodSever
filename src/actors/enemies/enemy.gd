class_name Enemy extends CombatActor
## Shared body of all regular enemies and dummies. What kind it is comes from EnemyConfig alone.

signal defeated(enemy: Enemy)
signal respawned
signal state_changed(previous: StringName, current: StringName)

const STATE_IDLE := &"idle"
const STATE_RETURN := &"return"
const STATE_APPROACH := &"approach"
const STATE_CIRCLE := &"circle"
const STATE_ATTACK := &"attack"
const STATE_REACTION := &"reaction"
const STATE_LAUNCHED := &"launched"
const STATE_KNOCKDOWN := &"knockdown"
const STATE_GET_UP := &"get_up"
const STATE_DEAD := &"dead"

const STATE_OF_WANT: Dictionary[EnemyBrain.Want, StringName] = {
	EnemyBrain.Want.HOLD: STATE_IDLE,
	EnemyBrain.Want.RETURN_HOME: STATE_RETURN,
	EnemyBrain.Want.APPROACH: STATE_APPROACH,
	EnemyBrain.Want.CIRCLE: STATE_CIRCLE,
	EnemyBrain.Want.ATTACK: STATE_ATTACK,
}

@export var config: EnemyConfig
@export var movement: MovementConfig

var brain: EnemyBrain
var target: CombatActor
## Where it was placed; dummies walk back to it.
var home: Transform3D

var _states: Dictionary[StringName, EnemyState] = {}
var _state: EnemyState
var _senses := EnemySenses.new()
var _frames_since_hit: float = 0.0
## The world is only known once physics runs.
var _ground_unknown: bool = true


func _ready() -> void:
	super()
	motor.setup(self, movement)
	health.maximum = config.max_health
	health.refill()
	if poise != null:
		poise.maximum = config.max_poise
		poise.refill()
	brain = EnemyBrain.new(config)
	home = global_transform
	for state: EnemyState in [
		EnemyIdleState.new(self), EnemyReturnState.new(self), EnemyApproachState.new(self),
		EnemyCircleState.new(self), EnemyAttackState.new(self), EnemyReactionState.new(self),
		EnemyLaunchedState.new(self), EnemyKnockdownState.new(self), EnemyGetUpState.new(self),
		EnemyDeadState.new(self),
	]:
		_states[state.id()] = state
	_state = _states[STATE_IDLE]


func current_state() -> StringName:
	return _state.id()


## Authored frames spent in the current state.
func state_frames() -> float:
	return _state.elapsed


func is_airborne() -> bool:
	return not motor.grounded and not _ground_unknown


## Horizontal way to the target. Only valid while there is one.
func to_target() -> Vector3:
	return _flat(target.global_position - global_position)


func to_home() -> Vector3:
	return _flat(home.origin - global_position)


func decide() -> void:
	if local_frames <= 0.0:
		return
	if _ground_unknown:
		_ground_unknown = false
		motor.probe_ground()
	runner.finish_if_complete()
	_find_target()
	_refill_when_calm()
	if _state.is_finished():
		_leave_state()
	if _state.is_free():
		_follow_brain()


func move() -> void:
	if local_frames <= 0.0:
		return
	defense.advance(local_frames)
	_state.elapsed += local_frames
	_state.move(local_frames)


func on_hit_received(event: HitEvent) -> void:
	_frames_since_hit = 0.0
	if config.is_immortal and event.result.damage >= health.current:
		# An emptied dummy starts over instead of dying.
		event.result.damage = minf(event.result.damage, health.maximum * 0.5)
		health.refill()
	super(event)
	var is_held_poise: bool = event.result.outcome == HitResult.Outcome.HIT and event.result.reaction == HitData.Reaction.NONE
	if is_held_poise and is_airborne() and not is_dead():
		# Nothing to stand on: poise cannot keep it in place (plan, I-12).
		_react_in_air(event)


## Makes the enemy new again at `at`. Only position and yaw are used.
func respawn(at: Transform3D) -> void:
	runner.interrupt()
	motor.stop()
	clock.reset()
	defense.reset()
	brain.reset()
	health.refill()
	if poise != null:
		poise.refill()
	target = null
	_frames_since_hit = 0.0
	_ground_unknown = true
	home = Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), at.origin)
	global_transform = home
	reset_physics_interpolation()
	_renew_target_point()
	change_state(STATE_IDLE)
	respawned.emit()


## Enters `next` even if it is already the current state.
func change_state(next: StringName) -> void:
	var previous: StringName = _state.id()
	_state = _states[next]
	_state.elapsed = 0.0
	_state.enter()
	state_changed.emit(previous, next)


## Accelerates towards a horizontal speed; falls when there is no ground.
func walk(speed: Vector3, frames: float) -> void:
	if motor.grounded:
		motor.run(speed, frames)
	else:
		motor.fly(Vector3.ZERO, frames)


## Moves by exactly `offset` this tick; falls when there is no ground.
func shift(offset: Vector3, frames: float) -> void:
	var seconds: float = CombatClock.frames_to_seconds(frames)
	if motor.grounded:
		motor.glide(offset.normalized(), offset.length(), offset.length() / seconds)
	else:
		motor.set_horizontal(offset / seconds)
		motor.fly(offset / seconds, frames)


func _react(event: HitEvent) -> void:
	brain.disturbed(context.random if context != null else null)
	var kind: HitData.Reaction = event.result.reaction
	if kind == HitData.Reaction.LAUNCH:
		change_state(STATE_LAUNCHED)
		_launched().throw_up(event.request.hit.launch_height_m, _push_of(event))
	elif is_airborne():
		_react_in_air(event)
	elif kind == HitData.Reaction.KNOCKDOWN:
		_enter_reaction(STATE_KNOCKDOWN, event)
	elif current_state() != STATE_KNOCKDOWN:
		# Whoever lies on the ground does not stand up in order to flinch.
		_enter_reaction(STATE_REACTION, event)


func _react_in_air(event: HitEvent) -> void:
	change_state(STATE_LAUNCHED)
	if event.request.hit.flags & HitData.FLAG_SLAM != 0:
		_launched().slam()
	else:
		_launched().hold(_push_of(event))


func _die(event: HitEvent) -> void:
	var hit: HitData = event.request.hit
	var dead: EnemyDeadState = _states[STATE_DEAD]
	dead.prepare(event.result.reaction, config.death_slide_frames, _push_of(event))
	if event.result.reaction == HitData.Reaction.LAUNCH:
		motor.jump(Motor.speed_for_height(hit.launch_height_m, movement.rise_gravity))
	elif is_airborne() and hit.flags & HitData.FLAG_SLAM != 0:
		motor.jump(-config.slam_speed)
	change_state(STATE_DEAD)
	_target_point().defeat()
	defeated.emit(self)


func _enter_reaction(state: StringName, event: HitEvent) -> void:
	(_states[state] as EnemyReactionState).prepare(
			event.result.reaction, event.result.reaction_frames, _push_of(event))
	change_state(state)


func _leave_state() -> void:
	var next: StringName = _state.next()
	if next == STATE_KNOCKDOWN:
		(_states[STATE_KNOCKDOWN] as EnemyKnockdownState).prepare(
				HitData.Reaction.KNOCKDOWN, defense.config.knockdown_frames, Vector3.ZERO)
	change_state(next)


func _follow_brain() -> void:
	_senses.has_target = target != null
	_senses.distance_to_home_m = to_home().length()
	if target != null:
		var offset: Vector3 = to_target()
		_senses.distance_m = offset.length()
		_senses.angle_deg = rad_to_deg((-global_basis.z).angle_to(offset)) if not offset.is_zero_approx() else 0.0
	var random: RandomNumberGenerator = context.random if context != null else null
	var wanted: StringName = STATE_OF_WANT[brain.think(_senses, local_frames, random)]
	if wanted == STATE_ATTACK and not motor.grounded:
		wanted = STATE_IDLE
	if wanted != current_state():
		change_state(wanted)


## The nearest opponent. Actors that left the arena are never kept.
func _find_target() -> void:
	target = null
	if context == null:
		return
	for other: CombatActor in context.opponents_of(self):
		if target == null or (global_position.distance_squared_to(other.global_position)
				< global_position.distance_squared_to(target.global_position)):
			target = other


func _refill_when_calm() -> void:
	_frames_since_hit += local_frames
	var is_due: bool = config.refill_after_frames > 0.0 and _frames_since_hit >= config.refill_after_frames
	if is_due and not is_dead() and health.current < health.maximum:
		health.refill()


## Away from the attacker, leaning a little towards the swing. The swing alone would throw the target
## sideways out of every string.
func _push_of(event: HitEvent) -> Vector3:
	var away := Vector3.ZERO
	if is_instance_valid(event.attacker):
		away = _flat(global_position - event.attacker.global_position).normalized()
	var push: Vector3 = away + _flat(event.direction) * config.knockback_sweep_share
	return push.normalized() * event.request.hit.knockback_m


func _launched() -> EnemyLaunchedState:
	return _states[STATE_LAUNCHED]


func _target_point() -> TargetPoint:
	return $TargetPoint


## A defeated TargetPoint cannot be revived, so a new one takes its place.
func _renew_target_point() -> void:
	var old: TargetPoint = _target_point()
	if old.is_targetable():
		return
	var fresh := TargetPoint.new()
	fresh.is_boss = old.is_boss
	fresh.position = old.position
	remove_child(old)
	old.queue_free()
	fresh.name = &"TargetPoint"
	add_child(fresh)


static func _flat(value: Vector3) -> Vector3:
	return Vector3(value.x, 0.0, value.z)
