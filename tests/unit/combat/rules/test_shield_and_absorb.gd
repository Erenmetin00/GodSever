extends GutTest
## Shields of enemies, absorbing stances and invulnerability in the resolver.

const CONFIG: DefenseConfig = preload("res://data/combat/defense_config.tres")

var request: HitRequest
var state: DefenceState


func before_each() -> void:
	request = HitRequest.new()
	request.hit = HitData.new()
	request.hit.power = 100.0
	request.hit.stagger = 20.0
	request.hit.reaction = HitData.Reaction.STUMBLE
	state = DefenceState.new()


func _resolve() -> HitResult:
	return HitResolver.resolve(request, state, CONFIG)


func test_a_shield_loses_value_and_prevents_the_reaction() -> void:
	state.is_shielded = true
	var result: HitResult = _resolve()
	assert_eq(result.outcome, HitResult.Outcome.GUARDED)
	assert_almost_eq(result.damage, 30.0, 0.001)
	assert_eq([result.guard_damage, result.stagger, result.reaction], [20.0, 0.0, HitData.Reaction.NONE])


func test_guard_crush_and_riposte_multiply() -> void:
	state.is_shielded = true
	request.hit.flags = HitData.FLAG_GUARD_CRUSH
	request.stagger_mult = 1.5
	assert_almost_eq(_resolve().guard_damage, 60.0, 0.001)


func test_an_absorbed_hit_costs_its_share_and_ends_the_stance() -> void:
	var defense := DefenseComponent.new()
	defense.config = CONFIG
	autofree(defense)
	defense.set_absorb(0.5)
	state = defense.snapshot()
	var result: HitResult = _resolve()
	assert_almost_eq(result.damage, 50.0, 0.001)
	assert_true(result.was_absorbed)
	assert_eq(result.reaction, HitData.Reaction.NONE)
	defense.note_result(result)
	assert_eq(defense.snapshot().absorb_share, 1.0, "only one hit")


func test_invulnerable_until_switched_off() -> void:
	var defense := DefenseComponent.new()
	defense.config = CONFIG
	autofree(defense)
	defense.set_invulnerable(true)
	defense.advance(200.0)
	assert_true(defense.snapshot().is_immune)
	defense.set_invulnerable(false)
	assert_false(defense.snapshot().is_immune)
