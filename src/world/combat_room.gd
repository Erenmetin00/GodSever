class_name CombatRoom extends MovementRoom
## Playable test room of Phase 3: two dummies, one Levy, a ring that starts encounters, and hit feedback.

const WEAPON: WeaponData = preload("res://data/weapons/greatsword/weapon_greatsword.tres")
const DEFENSE_CONFIG: DefenseConfig = preload("res://data/combat/defense_config.tres")
const HUD_SCENE: PackedScene = preload("res://scenes/ui/vitals_hud.tscn")
const FEEDBACK_SCENE: PackedScene = preload("res://scenes/vfx/feedback_director.tscn")
## Real time, because the dead stand still in their own.
const RESTART_FRAMES: float = 90.0
const LEVY_RETURN_FRAMES: float = 150.0

var director: CombatDirector
var training_dummy: Enemy
var sparring_dummy: Enemy
var levy: Enemy
var feedback: FeedbackDirector
var encounters: EncounterCourse
var session: FightSession

var _player_dead_frames: float = 0.0
var _levy_dead_frames: float = 0.0


func _ready() -> void:
	# The markers of the movement room would steal the lock from the enemies.
	get_node("Targets").free()
	super()
	director = CombatDirector.new()
	director.name = "CombatDirector"
	director.defense_config = DEFENSE_CONFIG
	add_child(director)
	director.add_actor(player)
	training_dummy = _add_enemy("training_dummy")
	sparring_dummy = _add_enemy("sparring_dummy")
	levy = _add_enemy("levy")
	encounters = $Encounters
	encounters.prepare(director)
	input.lock_direction_provider = _lock_direction
	_add_view()


func _physics_process(delta: float) -> void:
	super(delta)
	encounters.tick(player.global_position)
	session.tick(CombatClock.frames_per_tick())
	if player.is_dead():
		_player_dead_frames += CombatClock.frames_per_tick()
		if _player_dead_frames >= RESTART_FRAMES:
			restart()
	elif levy != null and levy.is_dead():
		_levy_dead_frames += CombatClock.frames_per_tick()
		if _levy_dead_frames >= LEVY_RETURN_FRAMES:
			_levy_dead_frames = 0.0
			levy.respawn(_marker("levy"))


## Everyone back to the start with full health.
func restart() -> void:
	_player_dead_frames = 0.0
	_levy_dead_frames = 0.0
	encounters.reset()
	player.revive(_spawn())
	if levy != null:
		training_dummy.respawn(_marker("training_dummy"))
		sparring_dummy.respawn(_marker("sparring_dummy"))
		levy.respawn(_marker("levy"))
	camera_rig.set_view(player.global_rotation.y, deg_to_rad(START_PITCH_DEG))
	camera_rig.snap()


## For whoever brings other enemies. Forgets them at once, because a freed enemy must never be asked again.
func clear_enemies() -> void:
	for enemy: Enemy in [training_dummy, sparring_dummy, levy]:
		if enemy != null:
			director.remove_actor(enemy)
			enemy.queue_free()
	training_dummy = null
	sparring_dummy = null
	levy = null


func _create_actors() -> void:
	super()
	player.weapon = WEAPON


func _add_enemy(kind: String) -> Enemy:
	var enemy: Enemy = (load("res://scenes/enemies/%s.tscn" % kind) as PackedScene).instantiate() as Enemy
	enemy.transform = _marker(kind)
	add_child(enemy)
	director.add_actor(enemy)
	return enemy


func _add_view() -> void:
	var visual: Node = player.get_node_or_null("Visual")
	if visual != null:
		visual.add_child(WEAPON.visual_scene.instantiate())
	if OS.is_debug_build():
		var shapes := HitDebugView.new()
		shapes.add_to_group(DebugOverlay.HIT_VIEWS)
		add_child(shapes)
	var hud: VitalsHud = HUD_SCENE.instantiate() as VitalsHud
	add_child(hud)
	hud.bind(player)
	feedback = FEEDBACK_SCENE.instantiate() as FeedbackDirector
	add_child(feedback)
	feedback.bind(director.context, camera_rig, player)
	feedback.rumble_device_provider = input.active_gamepad
	feedback.rumble_output = input.vibrate
	player.sever_started.connect(func(victim: CombatActor) -> void: camera_rig.shot.start(player, victim))
	player.sever_ended.connect(func(_is_completed: bool) -> void: camera_rig.shot.stop())
	session = FightSession.new()
	session.name = "FightSession"
	add_child(session)
	# Only the room that is really played may touch the player's files.
	session.begin(self, SaveSlots.new() if get_tree().current_scene == self else null)


func _marker(kind: String) -> Transform3D:
	return (get_node("Enemies/" + kind) as Marker3D).transform


func _lock_direction() -> Vector3:
	var locked: TargetPoint = targeting.locked_target()
	return locked.global_position - player.global_position if locked != null else Vector3.ZERO
