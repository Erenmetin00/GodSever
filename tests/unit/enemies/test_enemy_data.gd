extends GutTest
## Fairness and consistency of all enemy attacks (Combat Design 7.4, 7.5; Technical Architecture 7).

const CONFIGS: Dictionary[String, String] = {
	"res://data/enemies/levy/levy_config.tres": "res://scenes/enemies/levy.tscn",
	"res://data/enemies/shieldbearer/shieldbearer_config.tres": "res://scenes/enemies/shieldbearer.tscn",
	"res://data/enemies/lancer/lancer_config.tres": "res://scenes/enemies/lancer.tscn",
	"res://data/enemies/sparring/sparring_dummy_config.tres": "res://scenes/enemies/sparring_dummy.tscn",
}
const PLAYER_RADIUS_M: float = 0.35


func _attacks() -> Array[EnemyAttackData]:
	var result: Array[EnemyAttackData] = []
	for path: String in CONFIGS:
		result.append_array((load(path) as EnemyConfig).attacks)
	return result


func test_there_is_something_to_check() -> void:
	assert_eq(_attacks().size(), 10)


func test_telegraphs_and_damage() -> void:
	for attack: EnemyAttackData in _attacks():
		var action: ActionData = attack.action
		assert_eq(attack.telegraph_frames, action.startup_frames, action.id)
		assert_gte(attack.tracking_stop_frames, 8, action.id)
		for hit: HitData in action.hits:
			var minimum: int = 36 if hit.attack_class == HitData.AttackClass.UNPARRYABLE else 24
			assert_gte(action.startup_frames, minimum, action.id)
			assert_lte(hit.power, 350.0, action.id)
			assert_gt(hit.first_frame, action.startup_frames, action.id)
			assert_lte(hit.last_frame, action.last_active_frame(), action.id)
			assert_not_null(hit.feedback, action.id)


func test_id_equals_file_name() -> void:
	for attack: EnemyAttackData in _attacks():
		assert_eq("attack_%s" % attack.action.id, attack.action.resource_path.get_file().get_basename())


func test_paths_are_well_formed() -> void:
	for attack: EnemyAttackData in _attacks():
		var path: HitPathData = attack.action.path
		var id: StringName = attack.action.id
		assert_eq(path.frames[0], 0.0, id)
		assert_eq(int(path.frames[-1]), attack.action.total_frames(), id)
		assert_eq(path.grips.size(), path.frames.size(), id)
		assert_eq(path.directions.size(), path.frames.size(), id)
		for i: int in path.frames.size():
			assert_almost_eq(path.directions[i].length(), 1.0, 0.0001, id)
			if i > 0:
				assert_gt(path.frames[i], path.frames[i - 1], id)
				assert_lt(rad_to_deg(path.directions[i].angle_to(path.directions[i - 1])), 170.0, id)


## Whoever stands still at the longest distance must be hit, or the enemy would swing at the air.
func test_attacks_reach_as_far_as_the_brain_believes() -> void:
	for attack: EnemyAttackData in _attacks():
		var action: ActionData = attack.action
		var reach: float = 0.0
		for frame: int in range(action.startup_frames + 1, action.last_active_frame() + 1):
			reach = maxf(reach, action.motion_at(frame) - action.path.tip_at(frame).z)
		assert_gt(reach + PLAYER_RADIUS_M, attack.max_range_m, action.id)


func test_shown_weapon_is_the_weapon_that_hits() -> void:
	for config_path: String in CONFIGS:
		var enemy: Node = (load(CONFIGS[config_path]) as PackedScene).instantiate()
		var visual: EnemyVisual = enemy.get_node("Visual")
		for attack: EnemyAttackData in (load(config_path) as EnemyConfig).attacks:
			var path: HitPathData = attack.action.path
			assert_eq(visual.weapon_length_m, path.length_m, attack.action.id)
			assert_eq(visual.rest_grip, path.grip_at(0.0), attack.action.id)
			assert_almost_eq(visual.rest_direction.normalized(), path.direction_at(0.0), Vector3.ONE * 0.001)
		enemy.free()


func test_sparring_covers_every_attack_class_in_order() -> void:
	var config: EnemyConfig = load("res://data/enemies/sparring/sparring_dummy_config.tres")
	var classes: Array[int] = []
	for attack: EnemyAttackData in config.attacks:
		classes.append(attack.action.hits[0].attack_class)
	assert_eq(classes, [0, 1, 2, 3] as Array[int])
