class_name EncounterTestCase extends GutTest
## An arena with a floor, a director and a target that never dies.

const DEFENSE: DefenseConfig = preload("res://data/combat/defense_config.tres")

var director: CombatDirector
var opponent: FakeOpponent
var encounter: Encounter
var ground: StaticBody3D

var _saved_ticks: int


func before_all() -> void:
	_saved_ticks = Engine.physics_ticks_per_second


func after_each() -> void:
	Engine.physics_ticks_per_second = _saved_ticks


func step(ticks: int = 1) -> void:
	for i: int in ticks:
		await get_tree().physics_frame


func ticks_until(condition: Callable, limit: int) -> int:
	for i: int in limit + 1:
		if condition.call():
			return i
		await step()
	return -1


func setup(id: String, random_seed: int = 1) -> void:
	# A second floor at the same place would already change the fourth decimal.
	if not is_instance_valid(ground):
		ground = _floor()
		add_child_autofree(ground)
	director = CombatDirector.new()
	director.defense_config = DEFENSE
	director.context.random.seed = random_seed
	add_child_autofree(director)
	opponent = FakeOpponent.new()
	add_child_autofree(opponent)
	opponent.health.maximum = 1.0e9
	opponent.health.refill()
	director.add_actor(opponent)
	encounter = Encounter.new()
	encounter.data = load("res://data/encounters/encounter_%s.tres" % id)
	add_child_autofree(encounter)
	await step(2)


func kill(enemy: Enemy) -> void:
	var event := HitEvent.new()
	event.attacker = opponent
	event.defender = enemy
	event.request = HitRequest.new()
	event.request.hit = HitData.new()
	event.direction = Vector3.BACK
	event.result = HitResult.new()
	event.result.outcome = HitResult.Outcome.HIT
	event.result.damage = 1.0e6
	enemy.on_hit_received(event)


func _floor() -> StaticBody3D:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(300.0, 1.0, 300.0)
	collision.shape = shape
	body.add_child(collision)
	body.position.y = -0.5
	return body
