extends GutTest
## Proves the juggle simulator: it finds the endless juggle of an enemy without juggle weight, comes to an end when the
## rule holds, and going back to a saved moment changes nothing.

const Weightless := preload("res://tests/acceptance/support/juggles/weightless_enemy.gd")
const Weighted := preload("res://tests/acceptance/support/juggles/weighted_enemy.gd")
const PROOFS: Array[Array] = [
	[&"rule_ends_juggles", false], [&"rule_ends_juggles", true], [&"endless_is_found", false],
	[&"endless_is_found", true], [&"going_back_is_exact", false],
]


func lab(script: GDScript = null, has_wall: bool = false) -> JuggleLab:
	var result := JuggleLab.new(self, CombatKit.game())
	result.enemy_script = script
	result.has_wall = has_wall
	assert_true(await result.open(), "player and enemy")
	return result


func test_proof(case: Array = use_parameters(TestParts.mine(PROOFS))) -> void:
	await call(case[0], case[1])


func endless_is_found(has_wall: bool) -> void:
	var search := JuggleSearch.new(await lab(Weightless, has_wall))
	search.run()
	gut.p(search.summary())
	assert_ne(search.endless_line, "", "endless juggle")
	search.lab.finish()
	if search.endless_line == "":
		return
	# The search jumps between saved moments. What counts is the same line in a new world without them.
	var fresh: JuggleLab = await lab(Weightless, has_wall)
	for move: String in search.endless_line:
		assert_true(fresh.play(move), "move %s" % move)
	assert_false(fresh.has_stood_up, "stood up")
	assert_almost_eq(fresh.down_frames, search.longest_frames, 0.001)
	assert_eq(fresh.hits, search.longest_hits)
	fresh.finish()


func rule_ends_juggles(has_wall: bool) -> void:
	var search := JuggleSearch.new(await lab(Weighted, has_wall))
	search.width = 8
	search.run()
	gut.p(search.summary())
	assert_eq(search.endless_line, "")
	assert_true(search.is_closed, "every line that was followed ended")
	assert_gte(search.longest_hits, 4, "it did juggle")
	search.lab.finish()


func going_back_is_exact(_has_wall: bool) -> void:
	var random := RandomNumberGenerator.new()
	for number: int in 12:
		random.seed = number
		var jumping: JuggleLab = await lab()
		var straight: JuggleLab = await lab()
		for _i: int in 8:
			var saved: Array = jumping.save()
			for _detour: int in 2:
				jumping.play(jumping.moves[random.randi_range(0, jumping.moves.size() - 1)])
				jumping.play(jumping.moves[random.randi_range(0, jumping.moves.size() - 1)])
				jumping.load_state(saved)
			var move: String = jumping.moves[random.randi_range(0, jumping.moves.size() - 1)]
			assert_eq(jumping.play(move), straight.play(move))
			assert_eq(jumping.player.global_transform, straight.player.global_transform, "seed %d, player" % number)
			assert_eq(jumping.enemy.global_transform, straight.enemy.global_transform, "seed %d, enemy" % number)
			assert_eq(jumping.hits, straight.hits)
		jumping.finish()
		straight.finish()
