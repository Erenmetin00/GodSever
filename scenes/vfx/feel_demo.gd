extends Node3D
## Shows every kind of feedback in turn, without input, resolver or enemies. For looking and tuning only.
## Run this scene. Space: next case, Esc: quit. Pictures:
## godot --path . --fixed-fps 60 --resolution 1280x800 scenes/vfx/feel_demo.tscn -- --shots=<folder>
## The same pictures at 120 Hz: --fixed-fps 120 and additionally --hz=120.

const DemoActor: GDScript = preload("res://scenes/vfx/feel_demo_actor.gd")
const FEEDBACK_SCENE: PackedScene = preload("res://scenes/vfx/feedback_director.tscn")
const RIG_SCENE: PackedScene = preload("res://scenes/camera/camera_rig.tscn")
const PAUSE_FRAMES: float = 50.0
## Frames after the contact, negative = before it.
const SHOT_FRAMES: Array[int] = [-6, 0, 1, 3, 8, 18]
const SHOT_SIZE := Vector2i(640, 400)

const O := HitResult.Outcome
const K := HitData.AttackClass
const R := HitData.Reaction

## name, startup, stagger, attack class, profile, outcome, hitstop, reaction, reaction frames, enemy attacks, vertical
const CASES: Array[Array] = [
	["light", 12, 8.0, K.NORMAL, "light", O.HIT, 3, R.NONE, 0, false, false],
	["heavy", 20, 20.0, K.NORMAL, "heavy", O.HIT, 6, R.STUMBLE, 24, false, false],
	["finisher", 18, 24.0, K.NORMAL, "finisher", O.HIT, 6, R.KNOCKDOWN, 40, false, true],
	["launcher", 15, 14.0, K.NORMAL, "launcher", O.HIT, 7, R.LAUNCH, 40, false, true],
	["guard", 26, 10.0, K.NORMAL, "light", O.GUARDED, 3, R.NONE, 0, true, false],
	["parry", 26, 10.0, K.NORMAL, "light", O.PERFECT_PARRY, 8, R.NONE, 0, true, false],
	["dodge", 26, 10.0, K.NORMAL, "light", O.PERFECT_DODGE, 0, R.NONE, 0, true, false],
	["player_hit", 26, 10.0, K.NORMAL, "light", O.HIT, 3, R.FLINCH, 14, true, false],
	["crushing_break", 36, 20.0, K.CRUSHING, "heavy", O.GUARD_BROKEN, 6, R.GUARD_BREAK, 40, true, true],
	["unparryable", 36, 20.0, K.UNPARRYABLE, "heavy", O.HIT, 6, R.STUMBLE, 24, true, false],
	["shield", 20, 20.0, K.NORMAL, "heavy", O.GUARDED, 6, R.NONE, 0, false, false],
	["shield_break", 20, 20.0, K.NORMAL, "heavy", O.GUARDED, 6, R.GUARD_BREAK, 90, false, false],
	["absorb", 26, 10.0, K.NORMAL, "light", O.HIT, 3, R.NONE, 0, true, false],
	["charge_low", 20, 20.0, K.NORMAL, "heavy", O.IGNORED, 0, R.NONE, 0, false, false],
	["charge_full", 20, 20.0, K.NORMAL, "heavy", O.IGNORED, 0, R.NONE, 0, false, false],
	["plunge", 14, 26.0, K.NORMAL, "heavy", O.IGNORED, 0, R.NONE, 0, false, true],
	["sever", 45, 20.0, K.NORMAL, "heavy", O.IGNORED, 14, R.NONE, 0, false, true],
	["clash", 36, 20.0, K.CLASH, "heavy", O.PERFECT_PARRY, 8, R.NONE, 0, true, false],
]

var _director := CombatDirector.new()
var _player: CombatActor
var _enemy: CombatActor
var _rig: CameraRig
var _index: int = -1
var _age: float = 0.0
var _has_hit: bool = false
var _hit_age: float = 0.0
var _shot_folder: String = ""
var _sheet: Image

@onready var _label: Label = $Layer/Label


func _ready() -> void:
	add_child(_director)
	_player = _add_actor(CombatActor.Team.PLAYER, Vector3.ZERO, Color(0.48, 0.12, 0.24))
	_enemy = _add_actor(CombatActor.Team.ENEMY, Vector3(0.0, 0.0, -1.9), Color(0.33, 0.35, 0.4))
	_enemy.rotation.y = PI
	_rig = RIG_SCENE.instantiate()
	_rig.target = _player
	add_child(_rig)
	_rig.set_view(0.55, deg_to_rad(-14.0))
	_rig.snap()
	var feedback: FeedbackDirector = FEEDBACK_SCENE.instantiate()
	add_child(feedback)
	feedback.bind(_director.context, _rig, _player)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--shots="):
			_shot_folder = argument.trim_prefix("--shots=")
		elif argument.begins_with("--hz="):
			Engine.physics_ticks_per_second = argument.trim_prefix("--hz=").to_int()
	_next()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept"):
		_next()
	elif event.is_action_pressed(&"ui_cancel"):
		get_tree().quit()


## Runs before the director, whose node is a child.
func _physics_process(_delta: float) -> void:
	var before: float = _age
	_age += CombatClock.frames_per_tick()
	var case: Array = CASES[_index]
	var attacker: CombatActor = _enemy if case[9] else _player
	if before < 12.0 and _age >= 12.0:
		attacker.runner.request(_action(case))
		if case[0] == "sever":
			_player.emit_signal(&"sever_started", _enemy)
	if attacker.runner.is_running() and not _has_hit and attacker.runner.elapsed >= attacker.runner.action.startup_frames + 1:
		_has_hit = true
		_hit_age = _age
		_hit(case, attacker, _player if case[9] else _enemy)
	if _has_hit and _age - _hit_age > PAUSE_FRAMES + 40.0:
		_next()
	if _shot_folder != "":
		_take_shots(case, attacker)


func _next() -> void:
	_save_sheet()
	_index += 1
	if _index == CASES.size() and _shot_folder != "":
		get_tree().quit()
	_index %= CASES.size()
	_age = 0.0
	_has_hit = false
	_label.text = CASES[_index][0]
	for actor: CombatActor in [_player, _enemy]:
		actor.runner.interrupt()
		actor.clock.reset()
		(actor.get_node("Visual/BodyView") as ActorBodyView).reset()


func _add_actor(side: CombatActor.Team, at: Vector3, color: Color) -> CombatActor:
	var actor: CombatActor = (load("res://scenes/vfx/feel_demo_actor.tscn") as PackedScene).instantiate()
	actor.team = side
	actor.set(&"body_color", color)
	actor.position = at
	add_child(actor)
	_director.add_actor(actor)
	return actor


func _action(case: Array) -> ActionData:
	var startup: int = case[1]
	var hit := HitData.new()
	hit.first_frame = startup + 1
	hit.last_frame = startup + 5
	hit.stagger = case[2]
	hit.attack_class = case[3]
	hit.feedback = load("res://data/combat/feedback/feedback_%s.tres" % case[4])
	var action := ActionData.new()
	action.startup_frames = startup
	action.active_frames = 5
	action.recovery_frames = 28
	action.hits = [hit]
	action.is_plunge = case[0] == "plunge"
	action.path = _path(startup, case[10])
	return action


## Side cut from right to left, or a cut from above.
func _path(startup: int, is_vertical: bool) -> HitPathData:
	var path := HitPathData.new()
	path.length_m = 1.9
	path.radius_m = 0.15
	path.frames = [0.0, startup * 0.75, startup, startup + 2.5, startup + 5.0, startup + 33.0]
	var side: Array[Vector3] = [Vector3(0.3, 0.75, 0.6), Vector3(0.9, 0.35, 0.5), Vector3(0.95, 0.2, -0.3),
			Vector3(0.0, 0.0, -1.0), Vector3(-0.9, -0.1, -0.35), Vector3(0.3, 0.75, 0.6)]
	var down: Array[Vector3] = [Vector3(0.3, 0.75, 0.6), Vector3(0.1, 0.6, 0.8), Vector3(0.1, 0.9, -0.2),
			Vector3(0.0, 0.1, -1.0), Vector3(0.0, -0.4, -0.9), Vector3(0.3, 0.75, 0.6)]
	for direction: Vector3 in (down if is_vertical else side):
		path.directions.append(direction.normalized())
		path.grips.append(Vector3(0.35, 1.0, -0.25))
	return path


## What CombatDirector does with a resolved event.
func _hit(case: Array, attacker: CombatActor, defender: CombatActor) -> void:
	if case[5] == O.IGNORED:
		_tell(case)
		return
	var event := HitEvent.new()
	event.attacker = attacker
	event.defender = defender
	event.action = attacker.runner.action
	event.request = HitRequest.new()
	event.request.hit = event.action.hits[0]
	event.result = HitResult.new()
	event.result.outcome = case[5]
	event.result.hitstop_frames = case[6]
	event.result.reaction = case[7]
	event.result.reaction_frames = case[8]
	event.result.was_absorbed = case[0] == "absorb"
	event.result.guard_damage = 20.0 if (case[0] as String).begins_with("shield") else 0.0
	event.position = attacker.global_transform * Vector3(0.0, 1.1, -1.45)
	var motion: Vector3 = Vector3(0.0, 0.8 if case[0] == "launcher" else -0.8, -0.6) if case[10] else Vector3(-1.0, -0.1, -0.2)
	event.direction = (attacker.global_basis * motion).normalized()
	attacker.on_hit_dealt(event)
	defender.on_hit_received(event)
	attacker.clock.add_hitstop(event.result.hitstop_frames)
	defender.clock.add_hitstop(event.result.hitstop_frames)
	if event.result.outcome == O.PERFECT_DODGE:
		attacker.clock.add_timed_slow(&"perfect_dodge", 0.3, 24.0)
	_director.context.hit_resolved.emit(event)


## Events that are no contacts.
func _tell(case: Array) -> void:
	match case[0]:
		"charge_low":
			_player.emit_signal(&"charge_level_reached", 1)
		"charge_full":
			_player.emit_signal(&"charge_level_reached", 2)
		"plunge":
			_player.emit_signal(&"landed")
		"sever":
			_player.clock.add_hitstop(case[6])
			_enemy.clock.add_hitstop(case[6])
			_director.context.severed.emit(_player, _enemy)


func _take_shots(case: Array, attacker: CombatActor) -> void:
	var since: float = _age - _hit_age
	if not _has_hit:
		if not attacker.runner.is_running():
			return
		since = attacker.runner.elapsed - (case[1] as int) - 1.0
	var place: int = SHOT_FRAMES.find(roundi(since))
	if place < 0 or not is_equal_approx(since, roundf(since)):
		return
	await RenderingServer.frame_post_draw
	var picture: Image = get_viewport().get_texture().get_image()
	picture = picture.get_region(Rect2i((picture.get_size() - SHOT_SIZE) / 2, SHOT_SIZE))
	picture.convert(Image.FORMAT_RGB8)
	if _sheet == null:
		_sheet = Image.create_empty(SHOT_SIZE.x * 3, SHOT_SIZE.y * 2, false, Image.FORMAT_RGB8)
	_sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, SHOT_SIZE), Vector2i(place % 3, floori(place / 3.0)) * SHOT_SIZE)


func _save_sheet() -> void:
	if _sheet != null:
		_sheet.save_png(_shot_folder.path_join("%s.png" % CASES[_index][0]))
	_sheet = null
