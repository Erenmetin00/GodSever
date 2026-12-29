extends GutTest
## A director with player, enemy, camera and feedback. Events are made by hand: resolver and scanner are not needed.

const TestActor: GDScript = preload("res://tests/integration/feedback/feedback_test_actor.gd")
const FEEDBACK_SCENE: PackedScene = preload("res://scenes/vfx/feedback_director.tscn")
const RIG_SCENE: PackedScene = preload("res://scenes/camera/camera_rig.tscn")
const CONFIG: FeedbackConfig = preload("res://data/combat/feedback/feedback_config.tres")
const DELTA: float = 1.0 / 60.0

const O := HitResult.Outcome

var director: CombatDirector
var player: CombatActor
var enemy: CombatActor
var rig: CameraRig
var feedback: FeedbackDirector
var sounds: SoundPlayer
var impacts: ImpactPool
var rumbles: Array[Array] = []
var gamepad: int = 0


func before_each() -> void:
	rumbles.clear()
	gamepad = 0
	director = CombatDirector.new()
	director.defense_config = load("res://data/combat/defense_config.tres")
	add_child_autofree(director)
	director.set_physics_process(false)
	player = add_actor(CombatActor.Team.PLAYER, Vector3.ZERO)
	enemy = add_actor(CombatActor.Team.ENEMY, Vector3(0.0, 0.0, -2.0))
	rig = RIG_SCENE.instantiate()
	rig.target = player
	add_child_autofree(rig)
	rig.set_process(false)
	rig.update_rig(DELTA)
	add_feedback()


func add_feedback() -> void:
	feedback = FEEDBACK_SCENE.instantiate()
	add_child_autofree(feedback)
	feedback.set_process(false)
	feedback.bind(director.context, rig, player)
	feedback.rumble_device_provider = func() -> int: return gamepad
	feedback.rumble_output = func(device: int, weak: float, strong: float, seconds: float) -> void:
		rumbles.append([device, weak, strong, seconds])
	sounds = feedback.get_node("SoundPlayer")
	impacts = feedback.get_node("ImpactPool")


func add_actor(side: CombatActor.Team, place: Vector3, has_view: bool = true) -> CombatActor:
	var actor: CombatActor = TestActor.make(side, has_view)
	add_child_autofree(actor)
	actor.set_physics_process(false)
	actor.global_position = place
	actor.motor.grounded = true
	director.add_actor(actor)
	return actor


func profile(id: String) -> ImpactFeedbackData:
	return load("res://data/combat/feedback/feedback_%s.tres" % id)


func hit_event(outcome: HitResult.Outcome, id: String = "light", attacker: CombatActor = player,
		defender: CombatActor = enemy) -> HitEvent:
	var event := HitEvent.new()
	event.attacker = attacker
	event.defender = defender
	event.request = HitRequest.new()
	event.request.hit = HitData.new()
	event.request.hit.feedback = profile(id) if id != "" else null
	event.result = HitResult.new()
	event.result.outcome = outcome
	event.position = defender.global_position + Vector3.UP
	event.direction = Vector3.RIGHT
	return event


func resolve(event: HitEvent) -> void:
	director.context.hit_resolved.emit(event)


func render() -> void:
	feedback._process(DELTA)
	rig.update_rig(2.0 * DELTA)


func kick() -> Vector3:
	return (rig.get_node("Camera3D") as Camera3D).rotation


func fov() -> float:
	return (rig.get_node("Camera3D") as Camera3D).fov


func attack(startup: int = 20, attack_class: HitData.AttackClass = HitData.AttackClass.NORMAL, stagger: float = 20.0) -> ActionData:
	var hit := HitData.new()
	hit.first_frame = startup + 1
	hit.last_frame = startup + 5
	hit.attack_class = attack_class
	hit.stagger = stagger
	var action := ActionData.new()
	action.startup_frames = startup
	action.active_frames = 5
	action.recovery_frames = 25
	action.hits = [hit]
	return action
