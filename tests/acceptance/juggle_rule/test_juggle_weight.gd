extends "res://tests/acceptance/support/phase_3/phase_3_case.gd"
## Combat Design 6 and I-26 with exact weights: light 8, heavy 18, launcher 25, the enemy falls at 100.

const LAUNCHER: float = 25.0
const LIGHT: float = 8.0
const HEAVY: float = 18.0

var _bench: CombatBench
var _levy: CombatActor
var _friend: ProbeActor


func fight() -> bool:
	if not needs([WEIGHT]):
		return false
	_bench = await arena("levy", 6.0)
	_levy = actor(_bench, "levy")
	_friend = CombatKit.game().probe()
	_friend.team = CombatActor.Team.PLAYER
	_bench.add(_friend, &"friend", Vector3(3.0, 0.0, -6.0))
	await get_tree().physics_frame
	return true


## One hit in two ticks from now. `weight` as in the data of the weapon.
func strike(weight: float, reaction: HitData.Reaction, height: float = 0.0) -> void:
	var action: ActionData = ProbeActor.blast(2, HitData.AttackClass.NORMAL, reaction, 1.0)
	action.recovery_frames = 1
	action.hits[0].juggle_weight = weight
	action.hits[0].hitstop_frames = 0
	action.hits[0].launch_height_m = height
	action.hits[0].flags = HitData.FLAG_LAUNCH if height > 0.0 else 0
	# Poise is another rule.
	action.hits[0].stagger = 1000.0
	_friend.attack(action)
	var before: int = _bench.hits_on(&"levy").size()
	_bench.step(4)
	assert_eq(_bench.hits_on(&"levy").size(), before + 1, "every strike connects once")


func is_flying() -> bool:
	return not _levy.motor.grounded


## Weights from the documents in the data of the weapon.
func test_weights_of_the_weapon() -> void:
	if not needs([WEIGHT, WEAPON_FOLDER % "ah"]):
		return
	var weapon: WeaponData = CombatKit.game().weapon()
	for slot: StringName in weapon.actions:
		var weight: float = {&"bh": LAUNCHER}.get(slot, HEAVY if weapon.slot(slot).commitment != ActionData.Commitment.FREE else LIGHT)
		if slot == &"pl":
			# The design does not say whether it is light or heavy; the weapon's owner chose light (weapons.md).
			assert_has([LIGHT, HEAVY], weapon.slot(slot).hits[-1].juggle_weight, "GS-pl")
			continue
		assert_eq(weapon.slot(slot).hits[-1].juggle_weight, weight, "GS-%s" % slot)


## 25 + 9 x 8 = 97 still holds, the tenth light reaches 105.
func test_the_tenth_light_lets_it_fall() -> void:
	if not await fight():
		return
	strike(LAUNCHER, REACTIONS.LAUNCH, 3.2)
	_bench.step(12)
	for number: int in 9:
		strike(LIGHT, REACTIONS.FLINCH)
		_bench.step(4)
		assert_true(is_flying(), "after light %d" % (number + 1))
	var height: float = _levy.global_position.y
	strike(LIGHT, REACTIONS.FLINCH)
	for _i: int in 6:
		strike(LIGHT, REACTIONS.FLINCH)
	assert_lt(_levy.global_position.y, height - 0.5, "falls although it is hit again and again")
	_bench.step(60)
	assert_false(is_flying())


func test_no_launch_until_it_has_stood_again() -> void:
	if not await fight():
		return
	for _i: int in 4:
		strike(LAUNCHER, REACTIONS.LAUNCH, 3.2)
	_bench.step_until(func() -> bool: return not is_flying(), 120)
	assert_false(is_flying())
	# On the ground, but not on its feet: touching the ground clears nothing.
	_bench.step(5)
	strike(LAUNCHER, REACTIONS.LAUNCH, 3.2)
	_bench.step(3)
	assert_false(is_flying(), "launched from the ground with full weight")
	var stands: Callable = func() -> bool: return _levy.call(&"current_state") not in JuggleLab.DOWN
	assert_true(_bench.step_until(stands, 200), "gets up")
	_bench.step(2)
	strike(LAUNCHER, REACTIONS.LAUNCH, 3.2)
	_bench.step(3)
	assert_false(is_flying(), "a moment on its feet clears nothing, or it would never be free (Combat Design 6: 30f)")
	_bench.step(35)
	strike(LAUNCHER, REACTIONS.LAUNCH, 3.2)
	_bench.step(3)
	assert_true(is_flying(), "after standing freely it can be launched again")


## The launcher itself counts, and landing between two launches does not forgive it.
func test_weight_survives_a_landing() -> void:
	if not await fight():
		return
	for _i: int in 3:
		strike(LAUNCHER, REACTIONS.LAUNCH, 1.0)
		assert_true(_bench.step_until(func() -> bool: return not is_flying(), 120))
		_bench.step(3)
	strike(LAUNCHER, REACTIONS.LAUNCH, 1.0)
	_bench.step(2)
	assert_false(is_flying(), "the fourth launcher reaches 100")


## "Without a break": two times 20 free frames with a hit between them are not 30.
func test_a_hit_starts_the_wait_again(rate: int = use_parameters(RATES)) -> void:
	await at_rate(rate)
	if not await fight():
		return
	strike(LAUNCHER, REACTIONS.LAUNCH, 1.0)
	var is_free: Callable = func() -> bool: return _levy.call(&"current_state") in [&"idle", &"circle", &"approach", &"attack"]
	assert_true(_bench.step_until(is_free, ticks(300.0)), "gets up")
	_bench.step(ticks(20.0))
	assert_gt(_share(), 0.0, "20 free frames are too few")
	strike(LIGHT, REACTIONS.FLINCH)
	assert_false(is_free.call(), "the hit interrupts it")
	assert_true(_bench.step_until(is_free, ticks(120.0)), "recovers")
	_bench.step(ticks(20.0))
	assert_gt(_share(), 0.0, "the wait began again")
	_bench.step(ticks(12.0))
	assert_eq(_share(), 0.0, "30 frames without a break clear it")


func _share() -> float:
	return _levy.call(&"juggle_share")
