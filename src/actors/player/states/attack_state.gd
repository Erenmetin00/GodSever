class_name AttackState extends PlayerState
## Runs one ActionData of the weapon, on the ground or in the air. What may interrupt it is up to ActionRunner alone.

## Enemies further above or below do not stop the attack motion.
const BODY_REACH_M := 1.5

var _start_yaw: float
var _keeps_facing: bool = false
var _hold_left: float = 0.0
var _is_riposte: bool = false
var _launches: Array[HitEvent] = []
var _press: BufferedInput
var _charge_mult: float = 1.0
var _is_absorbing: bool = false
var _fallen_frames: float = 0.0


func id() -> StringName:
	return Player.STATE_ATTACK


## Called for every attack, also when a string continues without leaving the state. The runner has already started.
func begin(press: BufferedInput, is_riposte: bool, charge_mult: float = 1.0) -> void:
	var action: ActionData = player.runner.action
	_press = press
	_charge_mult = charge_mult
	_start_yaw = player.rotation.y
	_keeps_facing = press.direction == BufferedInput.Direction.BACK
	# A plunge hangs for its whole startup, whatever is left of it.
	_hold_left = action.startup_frames - player.runner.elapsed if action.is_plunge else float(action.air_hold_frames)
	_fallen_frames = 0.0
	_end_absorb()
	_is_riposte = is_riposte
	_launches = []


func exit(_intent: PlayerIntent) -> void:
	player.runner.cancel()
	player.defense.set_armour(HitData.Reaction.NONE)
	_end_absorb()


## The press that started the running attack; tells whether its button is still down.
func press() -> BufferedInput:
	return _press


func charge_mult() -> float:
	return _charge_mult


func is_riposte() -> bool:
	return _is_riposte


func note_hit(event: HitEvent) -> void:
	if event.action == player.runner.action and event.request.hit.flags & HitData.FLAG_LAUNCH != 0:
		_launches.append(event)


## The first hit that sent an enemy up, null if this attack launched nobody. Read when the jump comes, because
## poise cancels the reaction only after the attacker was told about the hit.
func successful_launch() -> HitEvent:
	for event: HitEvent in _launches:
		var is_there: bool = is_instance_valid(event.defender) and not event.defender.is_dead()
		if is_there and event.result.reaction == HitData.Reaction.LAUNCH:
			return event
	return null


func is_finished() -> bool:
	if not player.runner.is_running() or player.runner.is_complete():
		return true
	# Out of the world there is no landing.
	return _fallen_frames >= player.combat_config.plunge_max_fall_frames - ActionRunner.EPSILON


func can_jump() -> bool:
	return player.runner.can_cancel(ActionRunner.Cancel.JUMP) and super()


func can_dash() -> bool:
	return player.runner.can_cancel(ActionRunner.Cancel.DASH) and super()


func can_guard() -> bool:
	return player.runner.can_cancel(ActionRunner.Cancel.GUARD) and super()


func can_attack() -> bool:
	return player.runner.can_cancel(ActionRunner.Cancel.ATTACK)


func can_use_art() -> bool:
	return player.runner.can_cancel(ActionRunner.Cancel.ART)


func move(intent: PlayerIntent, frames: float) -> void:
	var runner: ActionRunner = player.runner
	var config: PlayerCombatConfig = player.combat_config
	runner.advance(frames)
	_update_armour()
	_update_absorb()
	if runner.phase() == ActionRunner.Phase.STARTUP:
		_turn(intent, frames)
	var action: ActionData = runner.action
	var step: float = action.motion_at(runner.elapsed) - action.motion_at(runner.previous_elapsed)
	if runner.is_waiting_for_ground():
		step = 0.0
	var brake_frames: float = config.air_attack_brake_frames if action.is_air else config.attack_brake_frames
	var offset: Vector3 = player.motor.brake(brake_frames, frames) - player.global_basis.z * step
	offset = player.motor.stop_at_ledge(_stop_at_enemies(offset), config.ledge_margin_m)
	var fall: float = _fall_frames(frames)
	if action.is_plunge and not runner.has_landed():
		_plunge(offset, fall)
	else:
		player.motor.carry(offset, fall)


## Landing ends an aerial attack; losing the ground ends one that needs it. A plunge goes on in both cases.
func after_contact() -> StringName:
	if player.runner.action.is_plunge:
		return id()
	return id() if player.runner.action.is_air != player.motor.grounded else player.locomotion_state()


func _plunge(offset: Vector3, fall: float) -> void:
	if fall > 0.0 and not player.motor.grounded:
		player.motor.plunge(offset, player.combat_config.plunge_fall_speed, fall)
		_fallen_frames += fall
	else:
		player.motor.carry(offset, fall)
	if player.motor.grounded and player.runner.phase() != ActionRunner.Phase.STARTUP:
		player.runner.land()
		player.plunge_landed.emit()


## Up to the turn limit, towards the lock, else the soft target, else the stick. The limit counts from the start of the attack.
func _turn(intent: PlayerIntent, frames: float) -> void:
	var wanted: Vector3 = intent.lock_direction
	if wanted.is_zero_approx():
		wanted = intent.aim_direction
	if wanted.is_zero_approx():
		# Back selected the launcher; it does not mean "turn around".
		wanted = Vector3.ZERO if _keeps_facing else intent.move_world()
	if wanted.is_zero_approx():
		return
	var limit: float = deg_to_rad(player.runner.action.turn_limit_deg)
	var turn: float = clampf(angle_difference(_start_yaw, atan2(-wanted.x, -wanted.z)), -limit, limit)
	player.motor.face(Vector3.FORWARD.rotated(Vector3.UP, _start_yaw + turn), frames)


func _update_armour() -> void:
	var action: ActionData = player.runner.action
	var frame: int = player.runner.frame()
	var is_armoured: bool = frame >= action.armour_first_frame and frame <= action.armour_last_frame
	player.defense.set_armour(action.armour if is_armoured else HitData.Reaction.NONE)


## The stance swallows one hit. DefenseComponent ends it with that hit, so it is raised only once.
func _update_absorb() -> void:
	var action: ActionData = player.runner.action
	var frame: int = player.runner.frame()
	var is_due: bool = frame >= action.absorb_first_frame and frame <= action.absorb_last_frame
	if is_due and not _is_absorbing:
		_is_absorbing = true
		player.defense.set_absorb(action.absorb_damage_share)
	elif not is_due:
		_end_absorb()


func _end_absorb() -> void:
	if _is_absorbing:
		_is_absorbing = false
		player.defense.set_absorb(1.0)


## Height is held first; gravity gets what is left of the tick.
func _fall_frames(frames: float) -> float:
	var held: float = minf(_hold_left, frames)
	if held > 0.0:
		_hold_left -= held
		player.motor.hold_height()
	return frames - held


func _stop_at_enemies(offset: Vector3) -> Vector3:
	if player.context == null or offset.is_zero_approx():
		return offset
	var direction: Vector3 = offset.normalized()
	var free: float = offset.length()
	for enemy: CombatActor in player.context.opponents_of(player):
		if enemy.is_solid():
			free = minf(free, _way_to(enemy, direction))
	return direction * free


## Metres until the bodies would come closer than the wanted gap, INF if the enemy is not in the way.
func _way_to(enemy: CombatActor, direction: Vector3) -> float:
	var gap: Vector3 = enemy.global_position - player.global_position
	if absf(gap.y) > BODY_REACH_M:
		return INF
	gap.y = 0.0
	var contact: float = player.body_radius_m + enemy.body_radius_m + player.combat_config.enemy_gap_m
	var ahead: float = gap.dot(direction)
	var aside_squared: float = gap.length_squared() - ahead * ahead
	if ahead <= 0.0 or aside_squared >= contact * contact:
		return INF
	return maxf(ahead - sqrt(contact * contact - aside_squared), 0.0)
