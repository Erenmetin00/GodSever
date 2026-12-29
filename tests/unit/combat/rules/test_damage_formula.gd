extends GutTest

var config: DefenseConfig = preload("res://data/combat/defense_config.tres")


## [power, weapon level, charge, bonus, is broken, resist, expected]
func test_formula() -> void:
	var cases: Array[Array] = [
		[100.0, 1.0, 1.0, 0.0, false, 0.0, 100.0],
		[0.0, 1.5, 1.6, 0.6, true, 0.0, 0.0],
		[100.0, 1.5, 1.0, 0.0, false, 0.0, 150.0],
		[100.0, 1.0, 1.6, 0.0, false, 0.0, 160.0],
		[100.0, 1.0, 1.0, 0.2, false, 0.0, 120.0],
		[100.0, 1.0, 1.0, 0.59, false, 0.0, 159.0],
		[100.0, 1.0, 1.0, 0.6, false, 0.0, 160.0],
		[100.0, 1.0, 1.0, 0.61, false, 0.0, 160.0],
		[100.0, 1.0, 1.0, 5.0, false, 0.0, 160.0],
		[100.0, 1.0, 1.0, 0.0, true, 0.0, 125.0],
		[100.0, 1.0, 1.0, 0.0, false, 0.3, 70.0],
		[150.0, 1.12, 1.6, 0.9, true, 0.1, 150.0 * 1.12 * 1.6 * 1.6 * 1.25 * 0.9],
	]
	for case: Array in cases:
		var request := HitRequest.new()
		request.hit = HitData.new()
		request.hit.power = case[0]
		request.weapon_level_mult = case[1]
		request.charge_mult = case[2]
		request.bonus_sum = case[3]
		var defence := DefenceState.new()
		defence.is_broken = case[4]
		defence.resist = case[5]
		assert_almost_eq(DamageFormula.damage(request, defence, config), case[6], 0.0001, str(case))


func test_guard_share_applies_to_the_whole_formula() -> void:
	var request := HitRequest.new()
	request.hit = HitData.new()
	request.hit.power = 100.0
	request.bonus_sum = 1.0
	var defence := DefenceState.new()
	defence.guard_frame = 20
	assert_almost_eq(HitResolver.resolve(request, defence, config).damage, 48.0, 0.0001)
