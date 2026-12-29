class_name EnemyReactions extends RefCounted
## What hits do to the body of an enemy, and the juggle weight that sets an end to it.
##
## The weight counts every hit that keeps the enemy from standing: launches, hits in the air (plan, I-26), and after
## a fall also the ones that knock it down again or stop it from getting up. Once it is full nothing holds the enemy
## any more until it has stood freely for some time. So it always gets up after a limited number of hits, and then has a
## moment to act. Clearing the weight at the first free tick would allow launching it again in that very tick.

var juggle := JuggleWeight.new()

var _enemy: Enemy
## Thrown up or knocked down, and has not stood long enough since.
var _has_fallen: bool = false
## Free frames on its feet without a break.
var _stood_frames: float = 0.0


func _init(enemy: Enemy) -> void:
	_enemy = enemy


func reset() -> void:
	juggle.clear()
	_has_fallen = false
	_stood_frames = 0.0


## Call in every tick. `is_standing`: on its feet and free to act, an attack included.
func advance(frames: float, is_standing: bool) -> void:
	_stood_frames = _stood_frames + frames if is_standing else 0.0
	if _stood_frames >= _enemy.config.juggle_clear_frames - EnemyState.FRAME_EPSILON:
		reset()


func react(event: HitEvent) -> void:
	var kind: HitData.Reaction = event.result.reaction
	var is_lying: bool = _enemy.current_state() == Enemy.STATE_KNOCKDOWN
	if kind == HitData.Reaction.LAUNCH:
		_launch(event)
	elif _enemy.is_airborne():
		react_in_air(event)
	elif is_lying and kind != HitData.Reaction.KNOCKDOWN:
		# Whoever lies on the ground does not stand up in order to flinch.
		pass
	elif not _has_fallen or _adds_weight(event):
		var state: StringName = Enemy.STATE_KNOCKDOWN if kind == HitData.Reaction.KNOCKDOWN else Enemy.STATE_REACTION
		enter(state, kind, event.result.reaction_frames, push_of(event))


## Also for hits whose reaction the poise prevented: there is nothing to stand on (Phase 2 plan, I-12).
func react_in_air(event: HitEvent) -> void:
	var is_held: bool = _adds_weight(event)
	if _enemy.current_state() != Enemy.STATE_LAUNCHED or is_held:
		_enter_launched()
	if event.request.hit.flags & HitData.FLAG_SLAM != 0:
		_launched().slam()
	elif is_held:
		_launched().hold(push_of(event))
	else:
		_launched().drop()


func die_from(event: HitEvent) -> void:
	var hit: HitData = event.request.hit
	if event.result.reaction == HitData.Reaction.LAUNCH:
		_enemy.motor.jump(Motor.speed_for_height(hit.launch_height_m, _enemy.movement.rise_gravity))
	elif _enemy.is_airborne() and hit.flags & HitData.FLAG_SLAM != 0:
		_enemy.motor.jump(-_enemy.config.slam_speed)
	die(event.result.reaction, push_of(event))


func die(kind: HitData.Reaction, push: Vector3) -> void:
	enter(Enemy.STATE_DEAD, kind, _enemy.config.death_slide_frames, push)


## `state` is one of the states that slide: reaction, knockdown, dead.
func enter(state: StringName, kind: HitData.Reaction, frames: float, push: Vector3 = Vector3.ZERO) -> void:
	_has_fallen = _has_fallen or state == Enemy.STATE_KNOCKDOWN
	(_enemy.state(state) as EnemyReactionState).prepare(kind, frames, push)
	_enemy.change_state(state)


## Away from the attacker, leaning a little towards the swing. The swing alone would throw the target
## sideways out of every string.
func push_of(event: HitEvent) -> Vector3:
	var away := Vector3.ZERO
	if is_instance_valid(event.attacker):
		away = Enemy.flat(_enemy.global_position - event.attacker.global_position).normalized()
	var push: Vector3 = away + Enemy.flat(event.direction) * _enemy.config.knockback_sweep_share
	return push.normalized() * event.request.hit.knockback_m


func _launch(event: HitEvent) -> void:
	if _adds_weight(event):
		_enter_launched()
		_launched().throw_up(event.request.hit.launch_height_m, push_of(event))
	elif _enemy.is_airborne():
		react_in_air(event)


## False if the enemy has had enough and this hit may not hold it.
func _adds_weight(event: HitEvent) -> bool:
	juggle.add(event.request.hit.juggle_weight)
	return not juggle.is_full()


func _enter_launched() -> void:
	_has_fallen = true
	_enemy.change_state(Enemy.STATE_LAUNCHED)


func _launched() -> EnemyLaunchedState:
	return _enemy.state(Enemy.STATE_LAUNCHED)
