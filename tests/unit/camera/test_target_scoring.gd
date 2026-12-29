extends GutTest

const NONE: float = TargetScoring.NOT_ELIGIBLE

var config: CameraConfig = preload("res://data/camera/camera_config.tres")


## Player at the origin facing -Z, camera 4 m behind him.
func _score(position: Vector3, input: Vector3 = Vector3.ZERO) -> float:
	return TargetScoring.soft_score(config, Vector3.ZERO, Vector3.FORWARD, input,
			Vector3(0.0, 0.0, 4.0), Vector3.FORWARD, position)


func _at_angle(degrees: float, distance: float) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(degrees)) * distance


func test_weights_are_50_30_20() -> void:
	assert_almost_eq(TargetScoring.weighted(config, 0.0, 1.0, 1.0), 0.5, 0.0001, "direction")
	assert_almost_eq(TargetScoring.weighted(config, 1.0, 0.0, 1.0), 0.3, 0.0001, "distance")
	assert_almost_eq(TargetScoring.weighted(config, 1.0, 1.0, 0.0), 0.2, 0.0001, "screen")


func test_perfect_target_scores_one() -> void:
	assert_almost_eq(_score(Vector3.ZERO), 1.0, 0.0001)


func test_range_limit_is_6_m() -> void:
	assert_ne(_score(_at_angle(0.0, 6.0)), NONE)
	assert_eq(_score(_at_angle(0.0, 6.01)), NONE)


func test_angle_limit_is_60_degrees_on_both_sides() -> void:
	for side: float in [-1.0, 1.0]:
		assert_ne(_score(_at_angle(side * 60.0, 3.0)), NONE)
		assert_eq(_score(_at_angle(side * 60.5, 3.0)), NONE)


func test_input_replaces_facing() -> void:
	var beside: Vector3 = _at_angle(-90.0, 3.0)
	assert_eq(_score(beside), NONE, "without input the facing counts")
	assert_ne(_score(beside, Vector3.RIGHT), NONE)
	assert_eq(_score(_at_angle(0.0, 3.0), Vector3.RIGHT), NONE, "input to the right excludes the front")


func test_input_strength_does_not_matter() -> void:
	var position: Vector3 = _at_angle(-70.0, 3.0)
	assert_almost_eq(_score(position, Vector3.RIGHT * 0.3), _score(position, Vector3.RIGHT), 0.0001)


func test_direction_outweighs_distance() -> void:
	assert_gt(_score(_at_angle(0.0, 5.0)), _score(_at_angle(50.0, 1.5)))


func test_nearer_wins_in_the_same_direction() -> void:
	assert_gt(_score(_at_angle(0.0, 2.0)), _score(_at_angle(0.0, 4.0)))


func test_height_does_not_count_as_angle() -> void:
	assert_ne(_score(Vector3(0.0, 4.0, 0.0)), NONE, "directly overhead")
	assert_ne(_score(Vector3(0.0, 4.0, -1.0)), NONE)


func test_side_angle_is_positive_to_the_right() -> void:
	assert_almost_eq(TargetScoring.side_angle(Vector3.ZERO, Vector3.FORWARD, Vector3(1.0, 0.0, -1.0)), PI / 4.0, 0.0001)
	assert_almost_eq(TargetScoring.side_angle(Vector3.ZERO, Vector3.FORWARD, Vector3(-1.0, 0.0, -1.0)), -PI / 4.0, 0.0001)


func test_lock_score_needs_the_target_in_view_and_in_reach() -> void:
	var limit: float = rad_to_deg(TargetScoring.half_view_angle(config))
	for case: Array in [[_at_angle(limit - 0.5, 10.0), true], [_at_angle(limit + 0.5, 10.0), false],
			[_at_angle(0.0, 25.0), true], [_at_angle(0.0, 25.1), false]]:
		var position: Vector3 = case[0]
		var rating: float = TargetScoring.lock_score(config, Vector3.ZERO, Vector3.ZERO, Vector3.FORWARD, position)
		assert_eq(rating != NONE, case[1] as bool, str(position))
