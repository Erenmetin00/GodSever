class_name ReferenceEnemy extends CombatActor
## Stand-in for the three enemy scenes of Phase 2, to prove the end-to-end tests. The game never uses it.

const LEVY_HEALTH: float = 180.0
const LEVY_POISE: float = 10.0
const REACH_M: float = 1.9
const WALK_SPEED: float = 3.0
## Hits in the air hold a target as long as the attacker (plan, I-12).
const AIR_HOLD_FRAMES: float = 10.0

## Planted mistake for the determinism test: random numbers from here instead of from the arena. They go on from fight
## to fight, as the engine's global ones do, but the test seeds them, so that it cannot fail by coincidence.
static var foreign_random: RandomNumberGenerator

var _walks: bool = false
var _attacks: bool = false
var _pause: float = 45.0
var _locked: float = 0.0
var _air_hold: float = 0.0
var _swing: ActionData = ProbeActor.blast(31, HitData.AttackClass.NORMAL, HitData.Reaction.FLINCH, 40.0, 1.4)


static func create(kit: CombatKit, kind: String) -> ReferenceEnemy:
	var actor := ReferenceEnemy.new()
	ActorParts.equip(actor, kit, LEVY_HEALTH if kind == "levy" else 1.0e6)
	actor._walks = kind == "levy"
	actor._attacks = kind != "training_dummy"
	if kind == "levy":
		var resistance := PoiseComponent.new()
		resistance.name = "PoiseComponent"
		resistance.maximum = LEVY_POISE
		actor.add_child(resistance)
	else:
		actor.push_weight = 0.0
	return actor


func _ready() -> void:
	super()
	motor.setup(self, load(ReferenceFighter.MOVEMENT) as MovementConfig)
	# Regular enemies are not protected by the fairness rules of the player.
	defense.config = defense.config.duplicate()
	defense.config.immunity_hits = 1000


func decide() -> void:
	if local_frames <= 0.0 or is_dead():
		return
	runner.finish_if_complete()
	_pause -= local_frames
	if _attacks and _locked <= 0.0 and _pause <= 0.0 and not runner.is_running() and _gap().length() < REACH_M:
		_pause = (foreign_random if foreign_random != null else context.random).randf_range(70.0, 120.0)
		runner.request(_swing)


func move() -> void:
	if local_frames <= 0.0 or is_dead():
		return
	_locked = maxf(_locked - local_frames, 0.0)
	defense.advance(local_frames)
	runner.advance(local_frames)
	if _air_hold > 0.0:
		_air_hold -= local_frames
		motor.stop()
	elif not motor.grounded:
		motor.fly(Vector3.ZERO, local_frames)
	elif _walks and _locked <= 0.0 and not runner.is_running() and _gap().length() > REACH_M * 0.8:
		motor.face(_gap(), local_frames)
		motor.run(_gap().normalized() * WALK_SPEED, local_frames)
	else:
		motor.run(Vector3.ZERO, local_frames)


func on_hit_received(event: HitEvent) -> void:
	if event.result.outcome == HitResult.Outcome.HIT and not motor.grounded:
		_air_hold = AIR_HOLD_FRAMES
	super(event)


func _react(event: HitEvent) -> void:
	_locked = event.result.reaction_frames
	if event.result.reaction == HitData.Reaction.LAUNCH:
		_locked = 40.0
		motor.jump(Motor.speed_for_height(event.request.hit.launch_height_m, 37.0))


func _die(_event: HitEvent) -> void:
	pass


func _gap() -> Vector3:
	var opponents: Array[CombatActor] = context.opponents_of(self)
	var way: Vector3 = opponents[0].global_position - global_position if not opponents.is_empty() else Vector3.ZERO
	return Vector3(way.x, 0.0, way.z)
