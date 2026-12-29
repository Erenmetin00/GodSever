extends "res://tests/acceptance/support/phase_3/phase_3_case.gd"
## Combat Design 8 and 9, I-28, I-29 and the Sever contract of the plan.

const LENGTH: float = 75.0
const KILL: float = 45.0
const SKIP_AFTER: float = 30.0

var _bench: CombatBench
var _victim: CombatActor
var _severed: Array[CombatActor] = []


## Player and a weak Levy that would be Broken at 20%.
func fight(share: float = 0.2, distance: float = 1.8, degrees: float = 0.0) -> bool:
	if not needs([SEVER, "res://src/actors/enemies/states/enemy_severed_state.gd"]):
		return false
	_bench = await arena("levy", distance)
	_victim = actor(_bench, "levy")
	_victim.global_position = Vector3(0.0, 0.0, -distance).rotated(Vector3.UP, deg_to_rad(degrees))
	_victim.health.current = _victim.health.maximum * share
	_severed.clear()
	_bench.director.context.severed.connect(func(by: CombatActor, victim: CombatActor) -> void:
		assert_eq(by, _bench.player)
		_severed.append(victim))
	_bench.step()
	return true


func press_sever() -> void:
	_bench.source.tap(InputActions.SEVER)
	_bench.step()


func is_severing() -> bool:
	return _bench.player.call(&"current_state") == &"sever"


func test_broken_from_a_fifth_of_the_health() -> void:
	if await fight(0.2):
		assert_true(_victim.is_broken(), "20%")
		_victim.health.current = _victim.health.maximum * 0.21
		assert_false(_victim.is_broken(), "21%")


func test_takes_a_quarter_more_when_broken() -> void:
	if await fight(0.2):
		_bench.source.tap(InputActions.LIGHT)
		_bench.step(ticks(20))
		assert_eq(_bench.hits.size(), 1)
		assert_almost_eq(_bench.hits[0].damage as float, 44.0 * 1.25, 0.01)


func test_only_in_reach_and_in_front(row: Array = use_parameters([
		[2.9, 0.0, true], [3.1, 0.0, false], [2.0, 55.0, true], [2.0, 65.0, false], [2.0, 180.0, false]])) -> void:
	if await fight(0.2, row[0], row[1]):
		press_sever()
		assert_eq(is_severing(), row[2], "%.1f m, %d degrees" % [row[0], row[1]])


func test_only_when_broken() -> void:
	if await fight(0.5):
		press_sever()
		assert_false(is_severing())


func test_kills_on_frame_45_and_lasts_75(rate: int = use_parameters(RATES)) -> void:
	await at_rate(rate)
	if not await fight():
		return
	press_sever()
	var began: float = _bench.local_time(PLAYER) - CombatClock.frames_per_tick()
	_bench.step_until(func() -> bool: return _victim.is_dead(), ticks(200))
	assert_almost_eq(_bench.local_time(PLAYER) - began, KILL, 0.01, "own frames until the death")
	assert_eq(_severed, [_victim] as Array[CombatActor], "told once")
	_bench.step_until(func() -> bool: return not is_severing(), ticks(200))
	# The tick that notices the end plays the first frame of the next state.
	assert_almost_eq(_bench.local_time(PLAYER) - began - CombatClock.frames_per_tick(), LENGTH, 0.01, "own frames in all")


## Combat Design 6.2.
func test_hitstop() -> void:
	if not await fight():
		return
	press_sever()
	_bench.step_until(func() -> bool: return _victim.is_dead(), ticks(200))
	var frozen: int = 0
	for _i: int in 30:
		_bench.step()
		frozen += 1 if _bench.player.local_frames == 0.0 else 0
	assert_eq(frozen, 14)


func test_skippable_after_30_frames_and_then_complete() -> void:
	if not await fight():
		return
	press_sever()
	var began: float = _bench.local_time(PLAYER) - 1.0
	while is_severing() and _bench.tick < 300:
		_bench.source.tap(InputActions.DASH)
		_bench.step()
	# The dash itself plays its first frame in this tick.
	assert_almost_eq(_bench.local_time(PLAYER) - began - 1.0, SKIP_AFTER, 0.01, "own frames before the dash")
	assert_true(_victim.is_dead(), "counts as completed")
	assert_eq(_severed.size(), 1)


func test_nobody_can_be_hurt_meanwhile() -> void:
	if not await fight():
		return
	var probe: ProbeActor = CombatKit.game().probe()
	_bench.add(probe, &"probe", Vector3(3.0, 0.0, 0.0))
	await get_tree().physics_frame
	var friend: ProbeActor = CombatKit.game().probe()
	friend.team = CombatActor.Team.PLAYER
	_bench.add(friend, &"friend", Vector3(-3.0, 0.0, 0.0))
	await get_tree().physics_frame
	press_sever()
	var health: Array[float] = [_bench.player.health.current, _victim.health.current]
	for _i: int in 3:
		probe.attack(ProbeActor.blast(3, HitData.AttackClass.UNPARRYABLE, REACTIONS.KNOCKDOWN))
		friend.attack(ProbeActor.blast(3, HitData.AttackClass.UNPARRYABLE, REACTIONS.LAUNCH))
		_bench.step(13)
		assert_true(is_severing())
		assert_eq([_bench.player.health.current, _victim.health.current] as Array[float], health)
	_bench.step_until(func() -> bool: return not is_severing(), 200)
	probe.attack(ProbeActor.blast(3))
	_bench.step(10)
	assert_lt(_bench.player.health.current, health[0], "afterwards Kael can be hit again")


func test_victim_is_released_when_kael_disappears() -> void:
	if not await fight():
		return
	press_sever()
	_bench.step(10)
	_bench.director.remove_actor(_bench.player)
	_bench.step(5)
	assert_false(_victim.is_dead())
	assert_ne(_victim.call(&"current_state"), &"severed")
	assert_false(_victim.defense.snapshot().is_immune, "can be hurt again")
	assert_eq(_severed.size(), 0)


func test_kael_is_released_when_the_victim_disappears() -> void:
	if not await fight():
		return
	press_sever()
	_bench.step(10)
	_bench.director.remove_actor(_victim)
	_victim.queue_free()
	await get_tree().physics_frame
	_bench.step(5)
	assert_false(is_severing())
	assert_false(_bench.player.defense.snapshot().is_immune, "can be hurt again")
	assert_eq(_severed.size(), 0)


## I-29, "the locked target first", although another one is nearer and straight ahead.
func test_locked_target_comes_first() -> void:
	if not await fight(0.2, 1.5):
		return
	var other: CombatActor = CombatKit.game().enemy("levy")
	_bench.add(other, &"other", Vector3(0.0, 0.0, -2.6).rotated(Vector3.UP, deg_to_rad(40.0)))
	await get_tree().physics_frame
	_bench.make_durable(other)
	other.health.current = other.health.maximum * 0.2
	_bench.source.lock_target = other
	_bench.step(2)
	press_sever()
	assert_eq(other.call(&"current_state"), &"severed")
	assert_ne(_victim.call(&"current_state"), &"severed")
