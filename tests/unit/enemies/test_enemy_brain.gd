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


func test_a_hit_starts_a_new_pause() -> void:
	assert_eq(_after_pause(2.0), W.ATTACK)
	brain.disturbed(random)
	assert_eq(brain.think(senses, 1.0, random), W.CIRCLE)


func test_no_target_no_randomness_needed() -> void:
	senses.has_target = false
	assert_eq(brain.think(senses, 1.0, null), W.HOLD)
