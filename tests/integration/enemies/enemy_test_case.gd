class_name EnemyTestCase extends GutTest
## Arena with a director, one enemy and a fake opponent. step() lets exactly one physics tick run.
## Hits are made by hand and applied between two ticks, which is where the director applies them.

const LEVY: PackedScene = preload("res://scenes/enemies/levy.tscn")
const SHIELDBEARER: PackedScene = preload("res://scenes/enemies/shieldbearer.tscn")
const LANCER: PackedScene = preload("res://scenes/enemies/lancer.tscn")
const TRAINING: PackedScene = preload("res://scenes/enemies/training_dummy.tscn")
const SPARRING: PackedScene = preload("res://scenes/enemies/sparring_dummy.tscn")
const DEFENSE: DefenseConfig = preload("res://data/combat/defense_config.tres")
const FAR := Vector3(0.0, 0.0, 100.0)

var director: CombatDirector
var enemy: Enemy
var opponent: FakeOpponent

var _saved_ticks: int


func before_all() -> void:
	_saved_ticks = Engine.physics_ticks_per_second


func after_each() -> void:
	Engine.physics_ticks_per_second = _saved_ticks


func step(ticks: int = 1) -> void:
	for i: int in ticks:
		await get_tree().physics_frame


## Ticks until `condition` holds; -1 when it never does.
func ticks_until(condition: Callable, limit: int) -> int:
	for i: int in limit + 1:
		if condition.call():
			return i
		await step()
	return -1


func state_is(state: StringName) -> Callable:
	return func() -> bool: return enemy.current_state() == state


## The enemy stands at the origin and looks along -Z, the opponent stands at `opponent_at`.
func setup(scene: PackedScene, opponent_at: Vector3 = FAR, hz: int = 60, random_seed: int = 1) -> void:
	Engine.physics_ticks_per_second = hz
	await step(2)
	_add_floor()
	director = CombatDirector.new()
	director.defense_config = DEFENSE
	director.context.random.seed = random_seed
	add_child_autofree(director)
	opponent = FakeOpponent.new()
	opponent.position = opponent_at
	add_child_autofree(opponent)
	enemy = scene.instantiate()
	add_child_autofree(enemy)
	director.add_actor(opponent)
	director.add_actor(enemy)
	await step(3)


func _add_floor() -> void:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(300.0, 1.0, 300.0)
	collision.shape = shape
	body.add_child(collision)
	body.position.y = -0.5
	add_child_autofree(body)


## A resolved hit from -Z, so knockback goes towards +Z.
func make_hit(reaction: HitData.Reaction, frames: float = 0.0, knockback_m: float = 0.0, damage: float = 10.0) -> HitEvent:
	var hit := HitData.new()
	hit.reaction = reaction
	hit.knockback_m = knockback_m
	var event := HitEvent.new()
	event.attacker = opponent
	event.defender = enemy
	event.request = HitRequest.new()
	event.request.hit = hit
	event.direction = Vector3.BACK
	event.result = HitResult.new()
	event.result.outcome = HitResult.Outcome.HIT
	event.result.reaction = reaction
	event.result.reaction_frames = frames
	event.result.damage = damage
	event.result.stagger = 100.0
	return event


func make_launch(height_m: float = 3.2) -> HitEvent:
	var event: HitEvent = make_hit(HitData.Reaction.LAUNCH)
	event.request.hit.launch_height_m = height_m
	event.request.hit.flags = HitData.FLAG_LAUNCH
	return event


func make_tough(who: Enemy = enemy) -> void:
	who.health.maximum = 1.0e9
	who.health.refill()


## Another enemy in the same arena.
func add_enemy(scene: PackedScene, at: Vector3) -> Enemy:
	var other: Enemy = scene.instantiate()
	other.position = at
	add_child_autofree(other)
	director.add_actor(other)
	return other


## Highest point reached within `ticks`.
func highest(ticks: int) -> float:
	var top: float = enemy.global_position.y
	for i: int in ticks:
		await step()
		top = maxf(top, enemy.global_position.y)
	return top
