extends "res://tests/acceptance/support/phase_3/phase_3_case.gd"
## Guard value of the Shieldbearer (Combat Design 8): stagger x1, x2 from GUARD_CRUSH, 90f broken at 0.

const BROKEN_FRAMES: float = 90.0
const STAGGER: float = 10.0

var _bench: CombatBench
var _enemy: CombatActor
var _friend: ProbeActor
var _guard: Node


## The striking probe stands in front of the shield or behind it.
func fight(is_behind: bool = false) -> bool:
	if not needs([GUARD_VALUE, SHIELDBEARER]):
		return false
	_bench = await arena("shieldbearer", 6.0)
	_enemy = actor(_bench, "shieldbearer")
	_guard = _enemy.get_node("GuardValueComponent")
	_friend = CombatKit.game().probe()
	_friend.team = CombatActor.Team.PLAYER
	_bench.add(_friend, &"friend", Vector3(0.0, 0.0, -9.0 if is_behind else -3.5))
	await get_tree().physics_frame
	return true


func strike(flags: int = 0, power: float = 100.0) -> Dictionary:
	var action: ActionData = ProbeActor.blast(2, HitData.AttackClass.NORMAL, REACTIONS.FLINCH, power, 4.0)
	action.recovery_frames = 1
	action.hits[0].flags = flags
	action.hits[0].hitstop_frames = 0
	action.hits[0].stagger = STAGGER
	_friend.attack(action)
	_bench.step(4)
	return _bench.hits_on(&"shieldbearer")[-1]


func test_shield_takes_stagger_and_lets_damage_through(crushes: bool = use_parameters([false, true])) -> void:
	if not await fight():
		return
	var before: float = _guard.get(&"current")
	var hit: Dictionary = strike(HitData.FLAG_GUARD_CRUSH if crushes else 0)
	assert_eq(hit.outcome, O.GUARDED)
	assert_almost_eq(before - (_guard.get(&"current") as float), STAGGER * (2.0 if crushes else 1.0), 0.01, "guard value lost")
	assert_almost_eq(hit.damage as float, 30.0, 0.01, "30% pass through")
	assert_eq(hit.reaction, REACTIONS.NONE)


func test_no_shield_from_behind() -> void:
	if not await fight(true):
		return
	var before: float = _guard.get(&"current")
	var hit: Dictionary = strike()
	assert_eq(hit.outcome, O.HIT)
	assert_almost_eq(hit.damage as float, 100.0, 0.01)
	assert_eq(_guard.get(&"current") as float, before)


func test_guard_breaks_for_90_frames(rate: int = use_parameters(RATES)) -> void:
	await at_rate(rate)
	if not await fight():
		return
	var needed: int = ceili((_guard.get(&"maximum") as float) / (2.0 * STAGGER))
	for number: int in needed:
		assert_false(_enemy.is_broken(), "before hit %d" % (number + 1))
		strike(HitData.FLAG_GUARD_CRUSH)
		_bench.step(ticks(4))
	assert_true(_enemy.is_broken(), "Broken, so it can be severed")
	assert_true(_enemy.can_be_severed())
	assert_eq(_bench.hits_on(&"shieldbearer")[-1].outcome, O.GUARD_BROKEN)
	var broke_at: float = _bench.hits_on(&"shieldbearer")[-1].tick
	assert_true(_bench.step_until(func() -> bool: return not _enemy.is_broken(), ticks(200)))
	assert_almost_eq((_bench.tick - 1 - broke_at) / ticks(1), BROKEN_FRAMES, 1.01, "frames")
	assert_eq(_bench.starts_of(&"shieldbearer").filter(func(s: Dictionary) -> bool: return s.tick > broke_at).size(), 0,
		"no attack while broken")
	assert_eq(_guard.get(&"current"), _guard.get(&"maximum"), "whole again")


## Combat Design 9: a Shieldbearer whose guard is broken can be severed at full health.
func test_broken_guard_allows_sever() -> void:
	if not needs([SEVER]) or not await fight():
		return
	_enemy.global_position = Vector3(0.0, 0.0, -2.0)
	_friend.global_position = Vector3(0.0, 0.0, 1.0)
	_bench.step()
	while not _enemy.is_broken() and _bench.tick < 200:
		strike(HitData.FLAG_GUARD_CRUSH, 0.0)
	_bench.source.tap(InputActions.SEVER)
	_bench.step(80)
	assert_true(_enemy.is_dead())


## Boss Bible 12.
func test_numbers(row: Array = use_parameters([["shieldbearer", 300.0, 30.0], ["lancer", 260.0, 20.0]])) -> void:
	if not needs([CombatKit.ENEMIES % row[0]]):
		return
	var enemy: CombatActor = CombatKit.game().enemy(row[0])
	add_child_autofree(enemy)
	assert_eq(enemy.health.maximum, row[1])
	assert_eq(enemy.poise.maximum, row[2])
