extends GutTest
## Player and enemies without weapons or AI; contacts are made by hand.

const TestActor: GDScript = preload("res://tests/integration/feedback/feedback_test_actor.gd")
const CONFIG: DefianceConfig = preload("res://data/combat/style/defiance_config.tres")

const O := HitResult.Outcome

var director: CombatDirector
var player: CombatActor
var enemy: CombatActor


func before_each() -> void:
	director = CombatDirector.new()
	director.defense_config = load("res://data/combat/defense_config.tres")
	add_child_autofree(director)
	director.set_physics_process(false)
	player = add_actor(CombatActor.Team.PLAYER, Vector3.ZERO)
	enemy = add_actor(CombatActor.Team.ENEMY, Vector3(0.0, 0.0, -2.0))


func add_actor(side: CombatActor.Team, place: Vector3) -> CombatActor:
	var actor: CombatActor = TestActor.make(side, false)
	(actor.get_node("DefenseComponent") as DefenseComponent).config = director.defense_config
	add_child_autofree(actor)
	actor.set_physics_process(false)
	actor.global_position = place
	director.add_actor(actor)
	return actor


func attack(id: StringName, commitment: ActionData.Commitment = ActionData.Commitment.FREE) -> ActionData:
	var hit := HitData.new()
	hit.first_frame = 11
	hit.last_frame = 14
	var action := ActionData.new()
	action.id = id
	action.startup_frames = 10
	action.active_frames = 4
	action.recovery_frames = 10
	action.commitment = commitment
	action.hits = [hit]
	return action


func start(actor: CombatActor, action: ActionData) -> void:
	actor.runner.interrupt()
	actor.runner.request(action)


func contact(attacker: CombatActor, defender: CombatActor, outcome: HitResult.Outcome = O.HIT) -> HitEvent:
	var event := HitEvent.new()
	event.attacker = attacker
	event.defender = defender
	event.action = attacker.runner.action
	event.request = HitRequest.new()
	event.request.hit = HitData.new()
	event.result = HitResult.new()
	event.result.outcome = outcome
	director.context.hit_resolved.emit(event)
	return event


## A whole attack that connects.
func strike(id: StringName, commitment: ActionData.Commitment = ActionData.Commitment.FREE) -> void:
	start(player, attack(id, commitment))
	contact(player, enemy)


## An attack of the enemy that ends like this.
func threaten(outcome: HitResult.Outcome) -> void:
	start(enemy, attack(&"levy_cut"))
	contact(enemy, player, outcome)
