extends "res://tests/acceptance/support/combat/resolver_cases.gd"
## Proves the matrix: a correct resolver passes, every planted mistake is found.


func resolver() -> Callable:
	return ReferenceResolver.resolve


func test_shifted_windows_are_caught() -> void:
	for field: String in ["dodge_frame", "guard_frame"]:
		for shift: int in [-1, 1]:
			var spoiled: Callable = func(r: HitRequest, d: DefenceState, c: DefenseConfig) -> HitResult:
				var state: DefenceState = DefenceMatrix.copy(d)
				state.set(field, maxi(d.get(field) + shift, 0))
				return ReferenceResolver.resolve(r, state, c)
			assert_gt(DefenceMatrix.check(spoiled, config).size(), 0, "%s %+d" % [field, shift])


## One wrong number in the data is one wrong window or reward.
func test_every_wrong_number_is_caught() -> void:
	var changes: Dictionary[String, Variant] = {
		ground_iframes = Vector2i(2, 10), air_iframes = Vector2i(2, 8), ground_perfect = Vector2i(2, 8),
		air_perfect = Vector2i(2, 5), parry_window = Vector2i(3, 9), parry_window_narrowed = Vector2i(3, 6),
		perfect_dodge_ichor = 11.0, perfect_dodge_slow = 0.6, perfect_dodge_slow_frames = 23.0, parry_ichor = 10.0,
		parry_resolve_damage = 80.0, parry_resolve_damage_clash = 40.0, parry_hitstop_frames = 7.0,
		guard_damage_share = 0.25, guard_break_frames = 30.0, broken_mult = 1.2, stumble_frames = 14.0,
	}
	for field: String in changes:
		var spoiled: DefenseConfig = config.duplicate()
		spoiled.set(field, changes[field])
		assert_gt(DefenceMatrix.check(ReferenceResolver.resolve, spoiled).size(), 0, field)


func test_wrong_damage_rules_are_caught() -> void:
	var uncapped: DefenseConfig = config.duplicate()
	uncapped.bonus_cap = 10.0
	assert_gt(DamageTable.check(ReferenceResolver.resolve, uncapped).size(), 0, "no cap")
	var level_in_cap: Callable = func(r: HitRequest, d: DefenceState, c: DefenseConfig) -> HitResult:
		var result: HitResult = ReferenceResolver.resolve(r, d, c)
		result.damage = minf(result.damage, r.hit.power * 1.6)
		return result
	assert_gt(DamageTable.check(level_in_cap, config).size(), 0, "cap over everything")
	var broken_as_bonus: Callable = func(r: HitRequest, d: DefenceState, c: DefenseConfig) -> HitResult:
		var result: HitResult = ReferenceResolver.resolve(r, d, c)
		if d.is_broken:
			result.damage *= (1.0 + minf(r.bonus_sum + 0.25, 0.6)) / (1.0 + minf(r.bonus_sum, 0.6)) / 1.25
		return result
	assert_gt(DamageTable.check(broken_as_bonus, config).size(), 0, "Broken added to the bonuses")


func test_wrong_priorities_are_caught() -> void:
	var ignores_class: Callable = func(r: HitRequest, d: DefenceState, c: DefenseConfig) -> HitResult:
		var request: HitRequest = DefenceMatrix.request(HitData.AttackClass.NORMAL)
		return ReferenceResolver.resolve(request if r.hit.attack_class == HitData.AttackClass.UNPARRYABLE else r, d, c)
	assert_gt(DefenceMatrix.check(ignores_class, config).size(), 0, "parrying the unparryable")
	var immune_later: Callable = func(r: HitRequest, d: DefenceState, c: DefenseConfig) -> HitResult:
		var state: DefenceState = DefenceMatrix.copy(d)
		state.is_immune = d.is_immune and d.dodge_frame == 0
		return ReferenceResolver.resolve(r, state, c)
	assert_gt(DefenceMatrix.check(immune_later, config).size(), 0, "reward while immune")


func test_the_stub_is_caught() -> void:
	var stub: Callable = func(_r: HitRequest, _d: DefenceState, _c: DefenseConfig) -> HitResult:
		return HitResult.new()
	assert_gt(DefenceMatrix.check(stub, config).size(), 200)
	assert_gt(DamageTable.check(stub, config).size(), 10)
