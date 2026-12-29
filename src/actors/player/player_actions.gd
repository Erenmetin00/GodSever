class_name PlayerActions extends RefCounted
## Starts what the presses mean. Which presses are legal is up to the states, which one wins is up to the buffer.

var charge: ChargeHold

var _player: Player
var _states: PlayerStates
var _air: AirBudget
var _attacks: AttackSelector


func _init(player: Player, states: PlayerStates, air: AirBudget) -> void:
	_player = player
	_states = states
	_air = air
	_attacks = AttackSelector.new(player, air)
	charge = ChargeHold.new(player)


func advance(frames: float) -> void:
	charge.advance(frames)
	_attacks.advance(frames)


## Call for every change of state, before the next one is entered.
func note_state(next: StringName) -> void:
	charge.note_state(next)
	if next != Player.STATE_GROUNDED and next != Player.STATE_ATTACK:
		_attacks.forget_string()


func reset() -> void:
	charge.end(false)
	_attacks.forget_string()


## All legal actions go into one call, so the buffer alone decides about priority.
func resolve(buffer: InputBuffer, intent: PlayerIntent) -> void:
	_try_charge()
	var state: PlayerState = _states.current
	var legal: Array[StringName] = state.legal_actions()
	legal.append_array(_attacks.legal_actions(buffer, state.can_attack(), state.can_use_art()))
	var victim: CombatActor = null
	if buffer.has(InputActions.SEVER) and state.can_sever():
		victim = SeverState.find_victim(_player, intent.lock_direction)
		if victim != null:
			legal.append(InputActions.SEVER)
	var press: BufferedInput = null if legal.is_empty() else buffer.consume(legal)
	if press == null:
		_try_release()
		return
	match press.action:
		InputActions.SEVER:
			_start_sever(victim)
		InputActions.DASH:
			_start_dash()
		InputActions.GUARD:
			_player.stop_sprint()
			_player.change_state(Player.STATE_GUARD, true)
		InputActions.JUMP:
			_start_jump()
		_:
			_start_attack(press)


func _start_sever(victim: CombatActor) -> void:
	_player.stop_sprint()
	_states.sever.prepare(victim)
	_player.change_state(Player.STATE_SEVER)


func _start_dash() -> void:
	_player.stop_sprint()
	charge.note_evade()
	if not _player.motor.grounded:
		_air.dashes -= 1
	if _player.current_state() == Player.STATE_REACTION:
		_player.tech_rolled.emit()
	_player.change_state(Player.STATE_DASH)


func _start_attack(press: BufferedInput) -> void:
	var is_art: bool = press.action == InputActions.WEAPON_ART
	_perform(_attacks.select(press), press, ActionRunner.Cancel.ART if is_art else ActionRunner.Cancel.ATTACK)


func _perform(action: ActionData, press: BufferedInput, kind: ActionRunner.Cancel, charge_mult: float = 1.0) -> void:
	# A charged attack has already spent the first part of its startup in the hold.
	var skipped: int = action.charge_skip_frames
	var is_riposte: bool = _player.defense.has_riposte()
	if is_riposte:
		# Half the startup rounded up remains (Combat Design 6); the clip starts later instead of playing faster.
		skipped += floori((action.startup_frames - skipped) * 0.5)
	if not _player.runner.request(action, skipped, kind):
		return
	if is_riposte:
		_player.defense.consume_riposte()
	_player.stop_sprint()
	_attacks.note_started(action)
	_player.change_state(Player.STATE_ATTACK)
	_states.attack.begin(press, is_riposte, charge_mult)


func _start_jump() -> void:
	var is_air_jump: bool = not _player.has_ground_jump()
	var is_attacking: bool = _player.current_state() == Player.STATE_ATTACK
	var launch: HitEvent = _states.attack.successful_launch() if is_attacking else null
	if _player.current_state() == Player.STATE_DASH:
		_player.try_sprint()
	charge.note_evade()
	_player.change_state(Player.STATE_AIRBORNE)
	if is_air_jump:
		_air.jumps -= 1
		_air.has_attack_string = true
		_player.motor.launch(_player.config.double_jump_height_m)
	elif launch != null and launch.request.hit.launch_height_m > 0.0:
		# Aerial pursuit: this jump, and only this one, reaches the height of the launched enemy.
		_player.motor.launch(launch.request.hit.launch_height_m)
	else:
		_player.motor.jump(_player.config.jump_speed)
	_states.airborne.pursue(launch.defender if launch != null and not is_air_jump else null)
	_air.end_coyote()
	_player.note_jump(is_air_jump)


## The neutral heavy becomes the hold if Heavy is still down when the first level is reached.
func _try_charge() -> void:
	if _player.current_state() != Player.STATE_ATTACK or _player.weapon == null:
		return
	var charged: ActionData = _player.weapon.slot(AttackSelector.SLOT_CHARGED)
	var runner: ActionRunner = _player.runner
	if charged == null or charged.charge_levels.is_empty() or not _attacks.is_neutral_heavy(runner.action):
		return
	# Active frames are never given up, so a weapon whose heavy is faster than its first level cannot charge this way.
	# Asked with the coming tick in mind, because ticks are fractions of a frame under slows and other game speeds.
	var is_reached: bool = runner.elapsed + _player.local_frames > charged.charge_levels[0].x + ActionRunner.EPSILON
	if is_reached and runner.elapsed <= runner.action.startup_frames + ActionRunner.EPSILON:
		if _states.attack.press().held:
			var press: BufferedInput = _states.attack.press()
			_player.change_state(Player.STATE_CHARGE)
			charge.begin(charged, press)


## The hold may always be let go; a carried charge waits until Kael may attack from the ground.
func _try_release() -> void:
	if not charge.is_due() or not _player.motor.grounded:
		return
	if _player.current_state() != Player.STATE_CHARGE and not _states.current.can_attack():
		return
	var action: ActionData = charge.action
	var multiplier: float = charge.multiplier()
	charge.end(true)
	_perform(action, charge.press, ActionRunner.Cancel.ATTACK, multiplier)
