class_name KaelTestCase extends MovementTestCase
## The real player with his Greatsword and the animated body. Rendered frames are made by hand, so that every moment
## between two ticks can be looked at.

const KAEL: PackedScene = preload("res://scenes/characters/kael.tscn")
const WEAPON: WeaponData = preload("res://data/weapons/greatsword/weapon_greatsword.tres")
const DELTA: float = 1.0 / 60.0

var kael: KaelView
var weapon: WeaponView
var director: CombatDirector

## Poses as drawn. The skeleton takes the work of its modifiers back as soon as it is drawn.
var _drawn: Array[Transform3D] = []


func setup_kael(hz: int = 60, at: Vector3 = Vector3.ZERO) -> void:
	await use_rate(hz)
	add_floor()
	director = CombatDirector.new()
	add_child_autofree(director)
	_drawn = []
	player = PLAYER_SCENE.instantiate()
	player.weapon = WEAPON
	source = ScriptedIntentSource.new()
	player.add_child(source)
	player.position = at
	kael = give_body(player)
	weapon = WEAPON.visual_scene.instantiate()
	player.get_node("Visual").add_child(weapon)
	add_child_autofree(player)
	director.add_actor(player)
	kael.skeleton().skeleton_updated.connect(_keep_drawn)
	await step(5)


## Puts the animated body where the placeholder is, before the player enters the tree.
static func give_body(to: Player) -> KaelView:
	var body: Node = to.get_node("Visual/Body")
	if body is KaelView:
		return body as KaelView
	var visual: Node = body.get_parent()
	visual.remove_child(body)
	body.free()
	var view: KaelView = KAEL.instantiate() as KaelView
	view.name = "Body"
	visual.add_child(view)
	(visual.get_node("BodyView") as ActorBodyView).config = load("res://data/combat/feedback/body_motion_kael.tres")
	return view


func hit(attacker_at: Vector3, outcome: HitResult.Outcome, reaction: HitData.Reaction, frames: float) -> void:
	var event := HitEvent.new()
	event.attacker = ScanTestActor.create(CombatActor.Team.ENEMY)
	event.attacker.position = attacker_at
	add_child_autofree(event.attacker)
	event.defender = player
	event.request = HitRequest.new()
	event.request.hit = HitData.new()
	event.result = HitResult.new()
	event.result.outcome = outcome
	event.result.reaction = reaction
	event.result.reaction_frames = frames
	event.direction = (player.global_position - attacker_at).normalized()
	player.on_hit_received(event)


## World place of a bone as drawn last.
func bone(bone_name: StringName) -> Transform3D:
	return kael.skeleton().global_transform * _drawn[kael.skeleton().find_bone(bone_name)]


func _keep_drawn() -> void:
	_drawn.resize(kael.skeleton().get_bone_count())
	for i: int in _drawn.size():
		_drawn[i] = kael.skeleton().get_bone_global_pose(i)
