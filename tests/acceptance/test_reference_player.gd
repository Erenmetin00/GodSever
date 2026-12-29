extends "res://tests/acceptance/support/player_movement_cases.gd"
## Proves the movement tests themselves: a correct player passes all of them,
## a slightly wrong one is caught.


func make_player() -> CharacterBody3D:
	return ReferencePlayer.new()


func test_3_percent_error_is_caught(rate: int = use_parameters(TICK_RATES)) -> void:
	assert_gt(MotionMath.deviation(await MovementMeasures.run_speed(await _spoiled(rate)), 6.5), TOLERANCE)
	assert_gt(MotionMath.deviation(await MovementMeasures.sprint_speed(await _spoiled(rate)), 8.5), TOLERANCE)
	assert_gt(MotionMath.deviation(await MovementMeasures.turn_speed(await _spoiled(rate)), 720.0), TOLERANCE)
	var jump: Dictionary = await MovementMeasures.jump(await _spoiled(rate))
	assert_gt(MotionMath.deviation(jump.height, 2.4), TOLERANCE)
	assert_gt(MotionMath.deviation(jump.rise_gravity, 37.0), TOLERANCE)
	var ground: Dictionary = await MovementMeasures.dash(await _spoiled(rate), 20.0, false)
	assert_gt(MotionMath.deviation(ground.distance, 4.5), TOLERANCE)


func test_coyote_time_2_frames_too_long_is_caught() -> void:
	var player := ReferencePlayer.new()
	player.coyote_error = 2.0
	var bench := PlayerBench.new()
	add_child_autofree(bench)
	bench.setup(player, Vector3(6.0, 1.0, 6.0))
	await bench.settle()
	assert_true(await MovementMeasures.coyote_jump_works(bench, 8), "the measurement sees the late jump")


func _spoiled(rate: int) -> PlayerBench:
	var bench: PlayerBench = await make_bench(rate)
	(bench.body as ReferencePlayer).error_scale = 1.03
	return bench
