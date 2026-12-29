class_name ProbeActor extends CombatActor
## Attacks exactly when a test says so and never moves by itself. Uses the scanner, defence and director under test.

## Speed of its actions, 5 = five authored frames per tick (tunnelling tests).
var speed: float = 1.0
var reactions: Array[HitData.Reaction] = []

var _next: ActionData


static func create(kit: CombatKit) -> ProbeActor:
	var actor := ProbeActor.new()
	ActorParts.equip(actor, kit, 1000.0)
	actor.push_weight = 0.0
	# The fairness rules protect only the player (Combat Design 7.5).
	var defence := actor.get_node("DefenseComponent") as DefenseComponent
	defence.config = defence.config.duplicate()
	defence.config.immunity_hits = 1000
	return actor


## One hit that reaches everyone within `radius_m`, active on exactly one frame. No geometry can shift its timing.
## The capsule is a ball around the actor. Its "weapon" is as long as the ball, because HitScanner looks for neighbours
## only as far as the weapon is long.
static func blast(at_frame: int, attack: HitData.AttackClass = HitData.AttackClass.NORMAL,
		reaction: HitData.Reaction = HitData.Reaction.NONE, power: float = 10.0, radius_m: float = 9.0) -> ActionData:
	var hit := HitData.new()
	hit.first_frame = at_frame
	hit.last_frame = at_frame
	hit.power = power
	hit.stagger = 10.0
	hit.attack_class = attack
	hit.reaction = reaction
	hit.hitstop_frames = 3
	var path := HitPathData.new()
	path.frames = [0.0, at_frame + 10.0]
	path.grips = [Vector3(0.0, 1.0, radius_m), Vector3(0.0, 1.0, radius_m)]
	path.directions = [Vector3.FORWARD, Vector3.FORWARD]
	path.length_m = radius_m * 2.0
	path.radius_m = radius_m
	var action := ActionData.new()
	action.id = &"probe_blast"
	action.startup_frames = at_frame - 1
	action.active_frames = 1
	action.recovery_frames = 10
	action.hits = [hit]
	action.path = path
	return action


## Frame 1 is played in the next tick.
func attack(action: ActionData) -> void:
	_next = action


func decide() -> void:
	if local_frames <= 0.0:
		return
	runner.finish_if_complete()
	if _next != null and runner.request(_next):
		_next = null


func move() -> void:
	defense.advance(local_frames)
	runner.advance(local_frames * speed)


func _react(event: HitEvent) -> void:
	reactions.append(event.result.reaction)


func _die(_event: HitEvent) -> void:
	pass
