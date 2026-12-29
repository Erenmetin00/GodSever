extends GutTest

const W := EnemyBrain.Want

var config: EnemyConfig
var brain: EnemyBrain
var senses: EnemySenses
var random: RandomNumberGenerator


func before_each() -> void:
	config = (load("res://data/enemies/levy/levy_config.tres") as EnemyConfig).duplicate()
	brain = EnemyBrain.new(config)
	senses = EnemySenses.new()
	senses.has_target = true
	random = RandomNumberGenerator.new()
	random.seed = 3


## Thinks until something other than waiting comes out.
func _after_pause(distance_m: float) -> EnemyBrain.Want:
	senses.distance_m = distance_m
	for i: int in ceili(config.pause_max_frames):
		brain.think(senses, 1.0, random)
	return brain.think(senses, 1.0, random)


func test_ignores_targets_outside_aggro_and_keeps_them_longer() -> void:
	senses.distance_m = config.aggro_range_m + 0.1
	assert_eq(brain.think(senses, 1.0, random), W.HOLD)
	senses.distance_m = config.aggro_range_m
	assert_eq(brain.think(senses, 1.0, random), W.APPROACH)
	senses.distance_m = config.lose_range_m - 0.1
	assert_eq(brain.think(senses, 1.0, random), W.APPROACH)
	senses.distance_m = config.lose_range_m + 0.1
	assert_eq(brain.think(senses, 1.0, random), W.HOLD)


func test_waits_before_the_first_attack() -> void:
	senses.distance_m = 2.0
	for i: int in floori(config.pause_min_frames):
		assert_eq(brain.think(senses, 1.0, random), W.CIRCLE)
	assert_eq(_after_pause(2.0), W.ATTACK)


func test_attacks_only_in_reach_and_in_front() -> void:
	assert_eq(_after_pause(3.0), W.APPROACH)
	senses.distance_m = brain.next_attack().max_range_m
	assert_eq(brain.think(senses, 1.0, random), W.ATTACK)
	senses.angle_deg = config.attack_angle_deg + 1.0
	assert_eq(brain.think(senses, 1.0, random), W.HOLD, "turns first")


func test_weights_decide_how_often() -> void:
	var cuts: int = 0
	senses.distance_m = 2.0
	brain.think(senses, 1.0, random)
	for i: int in 1000:
		brain.attack_started(random)
		if brain.next_attack().action.id == &"levy_cut":
			cuts += 1
	assert_between(cuts, 700, 800)


func test_a_hit_gives_a_short_break() -> void:
	assert_eq(_after_pause(2.0), W.ATTACK)
	brain.disturbed()
	for i: int in floori(config.pause_after_hit_frames):
		assert_eq(brain.think(senses, 1.0, random), W.CIRCLE)
	assert_eq(brain.think(senses, 1.0, random), W.ATTACK)


## Otherwise a player who never stops attacking is never attacked, and dodge and parry lose their meaning.
func test_steady_pressure_does_not_silence_it() -> void:
	senses.distance_m = 2.0
	brain.think(senses, 1.0, random)
	var frames: int = 0
	while brain.think(senses, 1.0, random) != W.ATTACK and frames < 1000:
		frames += 1
		if frames % 25 == 0:
			brain.disturbed()
	assert_lte(frames, 125)


func test_no_target_no_randomness_needed() -> void:
	senses.has_target = false
	assert_eq(brain.think(senses, 1.0, null), W.HOLD)


func test_without_a_turn_it_circles_and_changes_direction() -> void:
	assert_eq(_after_pause(2.0), W.ATTACK)
	senses.may_attack = false
	senses.has_turn = false
	var sides: Array[float] = []
	for i: int in 1000:
		assert_eq(brain.think(senses, 1.0, random), W.CIRCLE)
		if brain.circle_side not in sides:
			sides.append(brain.circle_side)
	assert_eq(sides.size(), 2)
	senses.distance_m = config.preferred_distance_m + config.distance_band_m + 0.1
	assert_eq(brain.think(senses, 1.0, random), W.APPROACH, "but does not fall back")
	senses.distance_m = 2.0
	senses.may_attack = true
	assert_eq(brain.think(senses, 1.0, random), W.ATTACK, "in reach it takes any free token")


func test_off_the_screen_it_walks_towards_the_view() -> void:
	assert_eq(_after_pause(2.0), W.ATTACK)
	senses.may_attack = false
	senses.has_turn = false
	for side: float in [1.0, -1.0]:
		senses.side_to_view = side
		assert_eq(brain.think(senses, 1.0, random), W.CIRCLE)
		assert_eq(brain.circle_side, side)
