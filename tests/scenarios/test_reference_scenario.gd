extends "res://tests/scenarios/support/scenario_cases.gd"
## Proves the scenario test: fakes repeat exactly, and hidden randomness or a dependency on visuals is found.


func kit() -> CombatKit:
	return CombatKit.fakes()


## Enough to prove the test; the 100 runs count for the real game.
func runs() -> int:
	return 3


## Only the real game may report runs to the runner.
func report(_same: int) -> void:
	pass


func after_each() -> void:
	ReferenceEnemy.foreign_random = null


func test_randomness_outside_the_arena_is_caught() -> void:
	ReferenceEnemy.foreign_random = RandomNumberGenerator.new()
	# Any seed but the 1 of the arena, which would give the very same numbers.
	ReferenceEnemy.foreign_random.seed = 2
	var first: PackedStringArray = await scenario.replay()
	assert_ne(first, expected, "not the numbers of the arena")
	assert_ne(await scenario.replay(), first, "and different ones in every fight")


func test_changed_start_is_caught() -> void:
	var other_seed: Callable = func(bench: CombatBench) -> void: bench.director.context.random.seed = 2
	assert_ne(await scenario.replay(other_seed), expected, "another seed")
	var weaker: Callable = func(bench: CombatBench) -> void: bench.player.set(&"weapon", _weaker_weapon())
	assert_ne(await scenario.replay(weaker), expected, "one thousandth less damage")


func _weaker_weapon() -> WeaponData:
	var weapon: WeaponData = ReferenceWeapon.greatsword()
	weapon.slot(&"l1").hits[0].power *= 0.999
	return weapon
