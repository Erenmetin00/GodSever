class_name PlayerCombatTestCase extends MovementTestCase
## A player with weapon, recording defence and director. Hits are made by hand: scanner and resolver have their own tests.

const BACK := BufferedInput.Direction.BACK
const TOWARD := BufferedInput.Direction.TOWARD

var defense: RecordingDefense
var weapon: WeaponData
var director: CombatDirector


func setup_combat(hz: int = 60, at: Vector3 = Vector3.ZERO, with_floor: bool = true) -> void:
	await use_rate(hz)
	if with_floor:
		add_floor()
	director = CombatDirector.new()
	director.defense_config = load("res://data/combat/defense_config.tres")
	add_child_autofree(director)
	player = PLAYER_SCENE.instantiate()
	var config: DefenseConfig = (player.get_node("DefenseComponent") as DefenseComponent).config
	player.get_node("DefenseComponent").set_script(RecordingDefense)
	defense = player.get_node("DefenseComponent")
	defense.config = config
	weapon = SampleWeapon.create()
	player.weapon = weapon
	source = ScriptedIntentSource.new()
	player.add_child(source)
	player.position = at
	add_child_autofree(player)
	watch_signals(player)
	director.add_actor(player)
	await step(5)
	defense.calls.clear()


func add_enemy(at: Vector3) -> DummyActor:
	var enemy: DummyActor = DummyActor.create(player.config)
	enemy.position = at
	add_child_autofree(enemy)
	enemy.defense.config = director.defense_config
	director.add_actor(enemy)
	return enemy


## Presses in the coming tick and lets it run.
func press_and_step(action: StringName, direction: BufferedInput.Direction = BufferedInput.Direction.NEUTRAL) -> void:
	source.press(action, direction)
	await step()


## Id of the running action, empty when none runs.
func action_id() -> StringName:
	return player.runner.action.id if player.runner.is_running() else &""


## Runs until the action has shown this frame completely.
func run_to_frame(frame: float) -> void:
	for i: int in 1000:
		if player.runner.elapsed >= frame - 0.001:
			return
		await step()
	fail_test("frame %.1f never came" % frame)


func hit_event(
	attacker: CombatActor, defender: CombatActor, outcome: HitResult.Outcome,
	reaction: HitData.Reaction = HitData.Reaction.NONE, frames: float = 0.0
) -> HitEvent:
	var event := HitEvent.new()
	event.attacker = attacker
	event.defender = defender
	event.action = attacker.runner.action
	event.request = HitRequest.new()
	event.request.hit = event.action.hits[0] if event.action != null else HitData.new()
	event.result = HitResult.new()
	event.result.outcome = outcome
	event.result.reaction = reaction
	event.result.reaction_frames = frames
	event.direction = (defender.global_position - attacker.global_position).normalized()
	return event


## What CombatDirector does with a resolved hit at the end of a tick.
func apply(event: HitEvent, hitstop: float = 0.0) -> void:
	event.attacker.on_hit_dealt(event)
	event.defender.on_hit_received(event)
	event.attacker.clock.add_hitstop(hitstop)
	event.defender.clock.add_hitstop(hitstop)
