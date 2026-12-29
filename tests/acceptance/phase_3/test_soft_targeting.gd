extends "res://tests/acceptance/support/phase_3/phase_3_case.gd"
## Combat Design 12: attacks turn Kael up to 60 degrees toward the best target in 6 m, scored by input direction 50%,
## distance 30%, screen centrality 20%. The score is computed here again from these words.

const SCORING := "res://src/camera/target_scoring.gd"
const CONFIG := "res://data/camera/camera_config.tres"
## Half the width of 70 degrees vertical at 16:9.
const HALF_VIEW_DEG: float = 51.2
const VIEW_ORIGIN := Vector3(0.0, 0.0, 4.2)


func test_best_of_two_targets() -> void:
	if not needs([SCORING]):
		return
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var compared: int = 0
	var wrong: Array[String] = []
	for _i: int in 4000:
		var input: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, random.randf_range(-1.0, 1.0))
		var places: Array[Vector3] = []
		for _j: int in 2:
			places.append((Vector3.FORWARD * random.randf_range(0.5, 7.0)).rotated(Vector3.UP, random.randf_range(-PI, PI)))
		var wanted: Array = places.map(wanted_score.bind(input))
		var found: Array = places.map(score.bind(input))
		for j: int in 2:
			if (found[j] >= 0.0) != (wanted[j] >= 0.0):
				wrong.append("eligible: %s with input %s" % [places[j], input])
		# Close calls depend on details the design leaves open.
		if minf(wanted[0] as float, wanted[1] as float) >= 0.0 and absf((wanted[0] as float) - (wanted[1] as float)) > 0.02:
			compared += 1
			if (found[0] > found[1]) != (wanted[0] > wanted[1]):
				wrong.append("better: %s or %s with input %s" % [places[0], places[1], input])
	assert_gt(compared, 100)
	assert_eq(wrong, [] as Array[String])


func score(place: Vector3, input: Vector3) -> float:
	return (load(SCORING) as GDScript).call(&"soft_score", load(CONFIG), Vector3.ZERO, Vector3.FORWARD, input,
		VIEW_ORIGIN, Vector3.FORWARD, place)


## -1 if it cannot be a target at all.
static func wanted_score(place: Vector3, input: Vector3) -> float:
	var off_input: float = rad_to_deg(input.angle_to(place))
	if off_input > 60.0 or place.length() > 6.0:
		return -1.0
	var off_screen: float = rad_to_deg(Vector3.FORWARD.angle_to(place - VIEW_ORIGIN))
	return (0.5 * (1.0 - off_input / 60.0) + 0.3 * (1.0 - place.length() / 6.0)
			+ 0.2 * (1.0 - minf(off_screen / HALF_VIEW_DEG, 1.0)))


## The other half: the attack really turns Kael, and never farther than 60 degrees.
func test_attack_turns_kael(row: Array = use_parameters([[20.0, 20.0], [-55.0, -55.0], [100.0, 60.0]])) -> void:
	if not needs([SCORING, SEVER]):
		return
	var bench: CombatBench = await duel(9.0)
	bench.source.aim_world = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(row[0] as float))
	bench.source.tap(InputActions.LIGHT)
	bench.step(20)
	assert_eq(attack_of(bench, "l1").size(), 1)
	var turned: float = rad_to_deg(Vector3.FORWARD.signed_angle_to(-bench.player.global_basis.z, Vector3.UP))
	assert_almost_eq(turned, row[1] as float, 1.0)
