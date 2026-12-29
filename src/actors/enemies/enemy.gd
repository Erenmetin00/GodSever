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
const STATE_SEVERED := &"severed"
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
## Only shielded enemies.
var guard: GuardValueComponent

var _states: Dictionary[StringName, EnemyState] = {}
var _state: EnemyState
var _senses := EnemySenses.new()
var _reactions: EnemyReactions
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
	guard = get_node_or_null("GuardValueComponent") as GuardValueComponent
	if guard != null:
		guard.maximum = config.max_guard
		guard.break_frames = config.guard_break_frames
		guard.refill()
	brain = EnemyBrain.new(config)
	_reactions = EnemyReactions.new(self)
	home = global_transform
	for state: EnemyState in [
		EnemyIdleState.new(self), EnemyReturnState.new(self), EnemyApproachState.new(self),
		EnemyCircleState.new(self), EnemyAttackState.new(self), EnemyReactionState.new(self),
		EnemyLaunchedState.new(self), EnemyKnockdownState.new(self), EnemyGetUpState.new(self),
		EnemySeveredState.new(self), EnemyDeadState.new(self),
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


func state(id: StringName) -> EnemyState:
	return _states[id]


## 0..1 of the juggle weight that makes it fall for good, for views.
func juggle_share() -> float:
	return _reactions.juggle.share() if _reactions != null else 0.0


func is_shield_raised() -> bool:
	if guard == null or guard.is_broken() or not motor.grounded:
		return false
	return _state.is_free() or (_state is EnemyAttackState and (_state as EnemyAttackState).keeps_shield_up())


func is_broken() -> bool:
	if is_dead():
		return false
	var is_weak: bool = health.current <= health.maximum * config.broken_health_share
	return is_weak or (guard != null and guard.is_broken())


func defence_against(event: HitEvent) -> DefenceState:
	var result: DefenceState = super(event)
	if is_shield_raised():
		var offset: Vector3 = flat(event.attacker.global_position - global_position)
		var angle: float = (-global_basis.z).angle_to(offset) if not offset.is_zero_approx() else 0.0
		result.is_shielded = rad_to_deg(angle) <= config.shield_half_angle_deg
	return result


## Not in the air, and only by one at a time.
func can_be_severed() -> bool:
	return super() and motor.grounded and current_state() != STATE_SEVERED


## Asked by the attacker: false as soon as this enemy left the fight or was released.
func is_severed_by(attacker: CombatActor) -> bool:
	return is_inside_tree() and _severed().is_held_by(attacker)


func begin_sever(by: CombatActor) -> void:
	if can_be_severed():
		_severed().begin(by)


func end_sever(by: CombatActor, is_completed: bool) -> void:
	if is_severed_by(by):
		_severed().end(is_completed)


## Death without a hit, by an execution.
func die_in_place() -> void:
	health.take(health.current)
	_reactions.die(HitData.Reaction.KNOCKDOWN, Vector3.ZERO)
	_note_death()
	died.emit()


## The body stays where the execution shows it.
func is_solid() -> bool:
	return super() and current_state() != STATE_SEVERED


## Horizontal way to the target. Only valid while there is one.
func to_target() -> Vector3:
	return flat(target.global_position - global_position)


func to_home() -> Vector3:
	return flat(home.origin - global_position)


func decide() -> void:
	if local_frames <= 0.0:
		return
	if _ground_unknown:
		_ground_unknown = false
		motor.probe_ground()
	runner.finish_if_complete()
	_find_target()
	_refill_when_calm()
	if current_state() == STATE_SEVERED and not _severed().is_attacker_here():
		_severed().end(false)
	if _state.is_finished():
		_leave_state()
	if _state.is_free():
		if motor.grounded:
			_reactions.note_standing()
		_follow_brain()


func move() -> void:
	if local_frames <= 0.0:
		return
	defense.advance(local_frames)
	if guard != null:
		guard.advance(local_frames)
	_state.elapsed += local_frames
	_state.move(local_frames)


func on_hit_received(event: HitEvent) -> void:
	_frames_since_hit = 0.0
	if config.is_immortal and event.result.damage >= health.current:
		# An emptied dummy starts over instead of dying.
		event.result.damage = minf(event.result.damage, health.maximum * 0.5)
		health.refill()
	if guard != null and event.result.guard_damage > 0.0 and guard.take(event.result.guard_damage):
		event.result.outcome = HitResult.Outcome.GUARD_BROKEN
		event.result.reaction = HitData.Reaction.GUARD_BREAK
		event.result.reaction_frames = config.guard_break_frames
	super(event)
	var is_held_poise: bool = event.result.outcome == HitResult.Outcome.HIT and event.result.reaction == HitData.Reaction.NONE
	if is_held_poise and is_airborne() and not is_dead():
		# Nothing to stand on: poise cannot keep it in place (plan, I-12).
		_reactions.react_in_air(event)


## Takes it out of the fight at once, for pools. respawn() brings it back.
func leave_fight() -> void:
	runner.interrupt()
	if context != null:
		context.tokens.release(self)
	target = null
	local_frames = 0.0
	_severed().let_go()


## Makes the enemy new again at `at`. Only position and yaw are used.
func respawn(at: Transform3D) -> void:
	motor.stop()
	clock.reset()
	defense.reset()
	brain.reset()
	health.refill()
	if poise != null:
		poise.refill()
	if guard != null:
		guard.refill()
	_reactions.reset()
	leave_fight()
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
	if previous == STATE_ATTACK and context != null:
		# However the attack ended, someone else may go now.
		context.tokens.release(self)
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
	brain.disturbed()
	_reactions.react(event)


func _die(event: HitEvent) -> void:
	_reactions.die_from(event)
	_note_death()


func _note_death() -> void:
	_target_point().defeat()
	defeated.emit(self)


func _leave_state() -> void:
	var next: StringName = _state.next()
	if next == STATE_IDLE and guard != null and guard.is_broken():
		# A flinch in between does not end a broken guard early.
		_reactions.enter(STATE_REACTION, HitData.Reaction.GUARD_BREAK, guard.broken_frames_left())
	elif next == STATE_KNOCKDOWN:
		_reactions.enter(STATE_KNOCKDOWN, HitData.Reaction.KNOCKDOWN, defense.config.knockdown_frames)
	else:
		change_state(next)


func _follow_brain() -> void:
	_senses.observe(self)
	var random: RandomNumberGenerator = context.random if context != null else null
	var wanted: StringName = STATE_OF_WANT[brain.think(_senses, local_frames, random)]
	if wanted == STATE_ATTACK and not (motor.grounded and context.tokens.acquire(self)):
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


func _severed() -> EnemySeveredState:
	return _states[STATE_SEVERED]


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


static func flat(value: Vector3) -> Vector3:
	return Vector3(value.x, 0.0, value.z)
