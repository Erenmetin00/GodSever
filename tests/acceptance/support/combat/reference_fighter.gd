class_name ReferenceFighter extends CombatActor
## The smallest player that follows the design, to prove the end-to-end tests. The game never uses it.

const EPSILON: float = 0.001
const MOVEMENT := "res://data/player/movement_config.tres"

var intent_source: IntentSource
var weapon: WeaponData
var config: MovementConfig = load(MOVEMENT)

## Planted mistakes, see test_reference_combat.gd.
static var eats_presses_in_hitstop: bool = false
static var stun_error: float = 0.0
static var string_error: float = 0.0
static var riposte_skip_error: int = 0

var _intent := PlayerIntent.new()
var _dash_length: float = 0.0
var _dash_time: float = 0.0
var _dash_direction: Vector3
var _dashes: int = 0
var _since_dash: float = 1000.0
var _is_guarding: bool = false
var _release_is_free: bool = false
var _locked: float = 0.0
var _is_riposte: bool = false


static func create(kit: CombatKit) -> ReferenceFighter:
	var actor := ReferenceFighter.new()
	ActorParts.equip(actor, kit, 1000.0)
	actor.team = Team.PLAYER
	actor.weapon = kit.weapon()
	return actor


func _ready() -> void:
	super()
	motor.setup(self, config)


func decide() -> void:
	_intent = intent_source.sample()
	if local_frames <= 0.0:
		if not eats_presses_in_hitstop:
			intent_source.buffer.extend_windows(CombatClock.frames_per_tick())
		return
	runner.finish_if_complete()
	if _is_dashing() and _dash_time >= _dash_length - EPSILON:
		_end_dash()
	if _is_guarding and not intent_source.buffer.is_held(InputActions.GUARD):
		_end_guard()
		_locked = 0.0 if _release_is_free else defense.config.guard_release_frames
	if _locked > EPSILON:
		return
	var press: BufferedInput = intent_source.buffer.consume(_legal())
	if press != null:
		_start(press)


func move() -> void:
	if local_frames <= 0.0:
		return
	_locked = maxf(_locked - local_frames, 0.0)
	_since_dash += local_frames
	defense.advance(local_frames)
	runner.advance(local_frames)
	if _is_dashing():
		_dash_time += local_frames
		var distance: float = config.ground_dash_distance_m if motor.grounded else config.air_dash_distance_m
		motor.glide(_dash_direction, distance * local_frames / _dash_length, 0.0)
	elif runner.is_running() and runner.action.is_air and runner.elapsed <= runner.action.air_hold_frames:
		motor.stop()
	elif motor.grounded:
		motor.run(_wanted_speed(), local_frames)
	else:
		motor.fly(Vector3.ZERO, local_frames)


func fill_request(request: HitRequest) -> void:
	request.stagger_mult = defense.config.riposte_stagger_mult if _is_riposte else 1.0


func on_hit_received(event: HitEvent) -> void:
	super(event)
	if event.result.outcome == HitResult.Outcome.PERFECT_PARRY:
		_release_is_free = true
	elif event.result.outcome == HitResult.Outcome.PERFECT_DODGE:
		_dashes = 0


func is_solid() -> bool:
	return super() and not _is_dashing()


func _react(event: HitEvent) -> void:
	_locked = event.result.reaction_frames + stun_error
	_end_dash()
	_end_guard()


func _die(_event: HitEvent) -> void:
	_locked = INF


func _is_dashing() -> bool:
	return _dash_length > 0.0


func _wanted_speed() -> Vector3:
	var free: bool = not runner.is_running() and not _is_guarding and _locked <= EPSILON
	if free:
		motor.face(_intent.move_world(), local_frames)
	return _intent.move_world() * config.run_speed if free else Vector3.ZERO


func _legal() -> Array[StringName]:
	var result: Array[StringName] = []
	if _is_dashing():
		return [InputActions.LIGHT]
	if runner.can_cancel(ActionRunner.Cancel.DASH):
		result.append(InputActions.DASH)
	if runner.can_cancel(ActionRunner.Cancel.GUARD) and motor.grounded and not _is_guarding:
		result.append(InputActions.GUARD)
	if runner.can_cancel(ActionRunner.Cancel.JUMP) and motor.grounded:
		result.append(InputActions.JUMP)
	if runner.can_cancel(ActionRunner.Cancel.ATTACK) and _follows_string():
		result.append_array([InputActions.LIGHT, InputActions.HEAVY])
	return result


## Planted mistake: the string continues later than its Cancel frame.
func _follows_string() -> bool:
	return not runner.is_running() or runner.elapsed >= runner.action.cancel_frame - 1.0 + string_error


func _start(press: BufferedInput) -> void:
	match press.action:
		InputActions.DASH:
			_start_dash()
		InputActions.GUARD:
			runner.cancel()
			_is_guarding = true
			_release_is_free = false
			defense.begin_guard()
		InputActions.JUMP:
			runner.cancel()
			_end_guard()
			motor.jump(config.jump_speed)
		_:
			_start_attack(press)


func _start_dash() -> void:
	runner.cancel()
	_end_guard()
	_dashes = _dashes + 1 if _since_dash < defense.config.dash_chain_frames else 1
	_since_dash = 0.0
	var is_air: bool = not motor.grounded
	_dash_length = config.air_dash_frames if is_air else config.ground_dash_frames
	_dash_time = 0.0
	_dash_direction = _intent.move_world().normalized()
	if _dash_direction.is_zero_approx():
		_dash_direction = -global_basis.z
	defense.begin_dodge(is_air, _dashes <= defense.config.dash_chain_free)


func _start_attack(press: BufferedInput) -> void:
	var slot: StringName = &"l1"
	if runner.is_running() and runner.action.followups.has(press.action):
		slot = StringName(String(runner.action.followups[press.action]).trim_prefix("gs_"))
	elif press.action == InputActions.HEAVY:
		slot = &"bh" if press.direction == BufferedInput.Direction.BACK else &"h"
	elif not motor.grounded:
		slot = &"al1"
	elif _is_dashing():
		slot = &"dl"
	_end_dash()
	_end_guard()
	var action: ActionData = weapon.slot(slot)
	_is_riposte = defense.has_riposte()
	defense.consume_riposte()
	# Half of the startup, rounded up, is left.
	runner.request(action, action.startup_frames / 2 + riposte_skip_error if _is_riposte else 0)


func _end_dash() -> void:
	_dash_length = 0.0
	defense.end_dodge()


func _end_guard() -> void:
	if _is_guarding:
		_is_guarding = false
		defense.end_guard()
