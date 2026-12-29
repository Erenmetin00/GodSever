extends GutTest
## Acceptance of a hit resolver. Subclasses say which one.

const CONFIG := "res://data/combat/defense_config.tres"

var config: DefenseConfig


func before_each() -> void:
	config = load(CONFIG) as DefenseConfig


func resolver() -> Callable:
	return HitResolver.resolve


func test_every_defence_state_against_every_attack_class() -> void:
	_expect_none(DefenceMatrix.check(resolver(), config))


func test_damage_formula() -> void:
	_expect_none(DamageTable.check(resolver(), config))


func test_resolver_is_pure() -> void:
	var request: HitRequest = DefenceMatrix.request(HitData.AttackClass.CLASH)
	var defence := DefenceState.new()
	defence.guard_frame = 10
	var before: Array = [_values(request), _values(request.hit), _values(defence), _values(config)]
	var first: HitResult = resolver().call(request, defence, config)
	var second: HitResult = resolver().call(request, defence, config)
	assert_eq([_values(request), _values(request.hit), _values(defence), _values(config)], before, "inputs are untouched")
	assert_eq(_values(first), _values(second), "same inputs, same result")
	assert_ne(first, second, "every contact has its own result")


## Hundreds of rows can fail for one reason; the first ones are enough to find it.
func _expect_none(findings: Array[String]) -> void:
	assert_eq(findings.size(), 0, "%d wrong, first: %s" % [findings.size(), "\n    ".join(findings.slice(0, 8))])


func _values(object: Object) -> Dictionary:
	var result: Dictionary = {}
	for property: Dictionary in object.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			result[property.name] = object.get(property.name as StringName)
	return result
