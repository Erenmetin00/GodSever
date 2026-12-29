extends "res://tests/acceptance/support/phase_3/phase_3_case.gd"
## I-27 against a striker who is quicker than any player: it hits in the very tick it likes, with the weights of the
## weapon. The juggle search asks what Kael can do, this asks whether the rule itself has a hole.

const LIGHT: float = 8.0
const HEAVY: float = 18.0
const LAUNCHER: float = 25.0
const ENEMIES: Array[String] = ["levy", "lancer", "shieldbearer"]
## More than twelve light knockdowns, each with lying (40f), getting up and a fall.
const LONGEST: float = 1200.0
const FRAMES: int = 3000

var _bench: CombatBench
var _enemy: CombatActor
var _friend: ProbeActor
var _down: int = 0
var _longest: int = 0
var _times_stood: int = 0


func fight(enemy: String) -> bool:
	if not needs([WEIGHT, CombatKit.ENEMIES % enemy]):
		return false
	_bench = await arena(enemy, 6.0)
	_enemy = actor(_bench, enemy)
	_friend = CombatKit.game().probe()
	_friend.team = CombatActor.Team.PLAYER
	# Behind the enemy, where no shield is.
	_bench.add(_friend, &"friend", Vector3(0.0, 0.0, -8.0))
	await get_tree().physics_frame
	_down = 0
	_longest = 0
	_times_stood = 0
	return true


func strike(reaction: HitData.Reaction, weight: float) -> void:
	var action: ActionData = ProbeActor.blast(1, HitData.AttackClass.NORMAL, reaction, 1.0)
	widen(action)
	action.recovery_frames = 1
	var hit: HitData = action.hits[0]
	hit.juggle_weight = weight
	hit.hitstop_frames = 0
	hit.stagger = 1000.0
	hit.knockback_m = 0.0
	hit.launch_height_m = 3.2 if reaction == REACTIONS.LAUNCH else 0.0
	hit.flags = HitData.FLAG_LAUNCH if reaction == REACTIONS.LAUNCH else 0
	_friend.attack(action)


func state() -> StringName:
	return _enemy.call(&"current_state")


func step() -> void:
	var was_down: bool = state() in JuggleLab.DOWN
	_bench.step()
	if state() in JuggleLab.DOWN:
		_down += 1
		_longest = maxi(_longest, _down)
	else:
		_times_stood += 1 if was_down else 0
		_down = 0


## Knocks it down again whenever it tries to get up, or already while it lies.
func test_knocked_down_again_and_again(enemy: String = use_parameters(ENEMIES)) -> void:
	for moment: StringName in [&"get_up", &"knockdown"]:
		if not await fight(enemy):
			return
		strike(REACTIONS.KNOCKDOWN, LIGHT)
		for _i: int in FRAMES:
			if state() == moment and not _friend.runner.is_running():
				strike(REACTIONS.KNOCKDOWN, LIGHT)
			step()
		assert_gt(_times_stood, 0, "%s stands up although it is hit in %s" % [enemy, moment])
		assert_lt(float(_longest), LONGEST)
		print("ENDLESS DOWN %s hit in %s: longest %df, stood %d times" % [enemy, moment, _longest, _times_stood])


func test_any_mixture(enemy: String = use_parameters(ENEMIES)) -> void:
	var worst: int = 0
	for number: int in 12:
		if not await fight(enemy):
			return
		var random := RandomNumberGenerator.new()
		random.seed = number + 1
		var rhythm: int = [1, 2, 4, 9, 16, 30][number % 6]
		for frame: int in FRAMES / 2:
			if frame % rhythm == 0 and not _friend.runner.is_running():
				var reaction: HitData.Reaction = [REACTIONS.FLINCH, REACTIONS.KNOCKDOWN, REACTIONS.LAUNCH][random.randi_range(0, 2)]
				strike(reaction, LAUNCHER if reaction == REACTIONS.LAUNCH else [LIGHT, HEAVY][random.randi_range(0, 1)])
			step()
		worst = maxi(worst, _longest)
		assert_gt(_times_stood, 0, "%s, seed %d" % [enemy, number + 1])
	assert_lt(float(worst), LONGEST)
	print("ENDLESS DOWN %s, mixtures: longest %df" % [enemy, worst])


## The way out of the rule that the search found: with full weight the enemy gets up, "stands" inside one tick, which
## clears the weight, and the launcher of that very tick takes it again. Real inputs, each on its first legal frame.
func test_loop_across_getting_up() -> void:
	if not needs([WEIGHT, CHARGE]):
		return
	var lab := JuggleLab.new(self, CombatKit.game())
	assert_true(await lab.open())
	for move: String in "B2" + "B1AB1".repeat(8):
		if not lab.play(move) or lab.has_stood_up:
			break
	print("ENDLESS DOWN levy, real inputs: down for %df with %d hits, stood up: %s" % [
		lab.down_frames, lab.hits, lab.has_stood_up])
	assert_true(lab.has_stood_up or not lab.is_down(), "the Levy stands for at least one tick")
	assert_eq(lab.finish(), [] as Array[String])


## Only reported: I-27 asks that it stands up, not that it can do something then.
func test_report_what_standing_up_is_worth(enemy: String = use_parameters(ENEMIES)) -> void:
	if not await fight(enemy):
		return
	var free_frames: int = 0
	strike(REACTIONS.LAUNCH, LAUNCHER)
	for _i: int in FRAMES:
		if not _friend.runner.is_running():
			strike(REACTIONS.LAUNCH, LAUNCHER)
		step()
		free_frames += 1 if state() not in JuggleLab.DOWN and state() != JuggleLab.REACTING else 0
	print("ENDLESS DOWN %s launched whenever possible: stood %d times in %d frames, %d free frames, %d attacks" % [
		enemy, _times_stood, FRAMES, free_frames, _bench.starts_of(StringName(enemy)).size()])
	assert_gt(_times_stood, 0)
