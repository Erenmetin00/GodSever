extends GutTest

const TELEGRAPH: TelegraphConfig = preload("res://data/combat/feedback/telegraph_config.tres")
const K := ColorVision.Kind


func test_grey_stays_grey_and_white_stays_white() -> void:
	for kind: K in K.values():
		for level: float in [0.0, 0.3, 1.0]:
			var seen: Color = ColorVision.seen(Color(level, level, level), kind)
			var away: float = Vector3(seen.r - level, seen.g - level, seen.b - level).length()
			assert_lt(away, 0.003, "%d %s" % [kind, level])


func test_red_and_green_fall_together_for_red_green_blindness_only() -> void:
	var red := Color(0.8, 0.3, 0.2)
	var green := Color(0.45, 0.5, 0.2)
	var normal: float = ColorVision.difference(red, green)
	for kind: K in [K.PROTAN, K.DEUTAN]:
		assert_lt(ColorVision.difference(ColorVision.seen(red, kind), ColorVision.seen(green, kind)), normal * 0.5)
	assert_gt(ColorVision.difference(ColorVision.seen(red, K.TRITAN), ColorVision.seen(green, K.TRITAN)), normal * 0.7)


func test_contrast_and_difference_against_known_values() -> void:
	assert_almost_eq(ColorVision.contrast(Color.BLACK, Color.WHITE), 21.0, 0.01)
	assert_almost_eq(ColorVision.contrast(Color("777777"), Color.WHITE), 4.48, 0.01)
	assert_almost_eq(ColorVision.difference(Color.BLACK, Color.WHITE), 100.0, 0.1)
	assert_almost_eq(ColorVision.difference(Color(1, 0, 0), Color(0, 1, 0)), 170.6, 0.5)


## Art Direction 3: Seal and Unparryable, Ichor and Crushing must not be confused.
func test_reserved_colours_keep_their_distance_for_everyone() -> void:
	var pairs: Array[Array] = [[Color("7a1f3d"), 2], [Color("f2d98b"), 1]]
	for kind: K in [K.NORMAL, K.PROTAN, K.DEUTAN, K.TRITAN]:
		for pair: Array in pairs:
			var danger: Color = TELEGRAPH.colors[pair[1]]
			var distance: float = ColorVision.difference(ColorVision.seen(pair[0], kind), ColorVision.seen(danger, kind))
			gut.p("%s %s %.0f" % [ColorVision.NAMES[kind], (pair[0] as Color).to_html(false), distance])
			assert_gt(distance, 20.0, ColorVision.NAMES[kind])
