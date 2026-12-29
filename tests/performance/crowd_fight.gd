class_name CrowdFight extends Node3D
## perf_crowd of the Performance Budget: 8 enemies of all kinds against a scripted player, and the cost of every
## director tick. With --fight=encounter a whole encounter plays again and again instead, and the ticks in which an
## enemy arrives are measured on their own (K-26). --fight=levies is the crowd of Phase 2, for comparison.
##
## Uses the combat room with all its feedback if it exists, otherwise the plain arena of this scene. The report says
## which, so that a cheap run without effects is never taken for the real thing. Argument: --room=off.

const PLAYER := "res://scenes/player/player.tscn"
const LEVY := "res://scenes/enemies/levy.tscn"
const LANCER := "res://scenes/enemies/lancer.tscn"
const SHIELDBEARER := "res://scenes/enemies/shieldbearer.tscn"
const FIGHTS: Dictionary[String, Array] = {
	"crowd": [LEVY, LANCER, LEVY, SHIELDBEARER], "levies": [LEVY], "encounter": [LEVY, LANCER, SHIELDBEARER],
}
const ENCOUNTER := "res://src/world/encounter.gd"
const ENCOUNTER_DATA := "res://data/encounters/encounter_lance_and_shield.tres"
const WEAPON := "res://data/weapons/greatsword/weapon_greatsword.tres"
const ROOM := "res://scenes/test/combat_room.tscn"
const DEFENCE := "res://data/combat/defense_config.tres"
const FEEDBACK_FOLDERS: Array[String] = ["src/feedback/", "src/vfx/", "src/audio/", "src/ui/"]
const ENEMIES: int = 8
const RADIUS_M: float = 7.0
const RESPAWN_TICKS: int = 60
## Performance Budget 2: gameplay, physics and AI in one tick, at 60 and at 120 Hz.
const TICK_LIMIT_MS: float = 5.5
const TICK_LIMIT_120_HZ_MS: float = 2.75
const TICK_LIMITS: Dictionary[int, float] = {60: TICK_LIMIT_MS, 120: TICK_LIMIT_120_HZ_MS}

## Callables that create the parts. Tests put fakes here.
## A method, because exported builds cannot resolve `CombatDirector.new` as a value.
var make_director: Callable = _new_director
var make_player: Callable = _load_actor.bind(PLAYER)
## Gets the path of the scene.
var make_enemy: Callable = _load_actor
var fight: String = "crowd"
var allows_room: bool = true

var director: CombatDirector
var player: CombatActor
var problems: Array[String] = []

var _encounter: Node3D
var _arrivals: int = 0
var _has_arrived: bool = false
var _arena: Node = self
var _room: Node
var _tick_ms := PackedFloat64Array()
## Creating a new enemy happens in a tick too, but is no part of the director's work.
var _spawn_ms := PackedFloat64Array()
## Everything scripts do in a tick: with and without a new enemy in it.
var _scripts_ms := PackedFloat64Array()
var _scripts_with_spawn_ms := PackedFloat64Array()
var _tick_began: int = 0
var _is_measuring: bool = false
var _contacts: int = 0
var _kills: int = 0
## Ticks at which a new enemy appears.
var _respawns: Array[int] = []
var _tick: int = 0
var _next_place: int = 0


func _ready() -> void:
	add_to_group(PerfRunner.PARTS)
	# Last of all scripts, so that the time since the start of the tick contains the others.
	process_physics_priority = 1000
	get_tree().physics_frame.connect(func() -> void: _tick_began = Time.get_ticks_usec())
	fight = BenchArgs.from_command_line().text("fight", fight)
	if fight not in FIGHTS:
		problems.append("unknown fight %s, choose one of %s" % [fight, ", ".join(FIGHTS.keys())])
	if allows_room and BenchArgs.from_command_line().is_on("room", true) and ResourceLoader.exists(ROOM):
		_use_room()
	if director == null:
		_use_own_arena()
	if player != null:
		_start_fight()
	elif problems.is_empty():
		problems.append("no player was created")
	if not problems.is_empty():
		for problem: String in problems:
			printerr("BENCH: ", problem)
		if _is_benchmark():
			get_tree().quit(1)


## Only a real benchmark may end the program, a test may not.
func _is_benchmark() -> bool:
	return get_tree().current_scene != null and get_tree().current_scene.is_ancestor_of(self)


func _physics_process(_delta: float) -> void:
	if director == null or not problems.is_empty():
		return
	var spawn_began: int = Time.get_ticks_usec()
	var has_spawned: bool = _bring_encounter() if _encounter != null else _bring_respawns()
	if _is_measuring and has_spawned:
		_spawn_ms.append((Time.get_ticks_usec() - spawn_began) / 1000.0)
	var before: int = Time.get_ticks_usec()
	director.tick()
	if _is_measuring:
		_tick_ms.append((Time.get_ticks_usec() - before) / 1000.0)
		var whole: PackedFloat64Array = _scripts_with_spawn_ms if has_spawned else _scripts_ms
		whole.append((Time.get_ticks_usec() - _tick_began) / 1000.0)
	_tick += 1


func _bring_respawns() -> bool:
	var has_spawned: bool = false
	while not _respawns.is_empty() and _respawns[0] <= _tick:
		_respawns.pop_front()
		_spawn()
		has_spawned = true
	return has_spawned


## The encounter's own tick, called from here so that it can be timed. True if someone arrived.
func _bring_encounter() -> bool:
	_has_arrived = false
	if _encounter.call(&"remaining") == 0 and _tick % RESPAWN_TICKS == 0:
		_encounter.call(&"reset")
		_encounter.call(&"start")
	_encounter.call(&"_physics_process", get_physics_process_delta_time())
	return _has_arrived


func begin_measuring() -> void:
	_is_measuring = true
	_arrivals = 0
	_contacts = 0
	_kills = 0


func bench_name() -> String:
	return "crowd"


func bench_report() -> Dictionary:
	var ticks: Dictionary = BenchStats.summarize(_tick_ms)
	ticks.share_within_5_5_ms = BenchStats.share_within(_tick_ms, TICK_LIMIT_MS)
	ticks.share_within_2_75_ms = BenchStats.share_within(_tick_ms, TICK_LIMIT_120_HZ_MS)
	ticks.limit_at_this_rate_ms = TICK_LIMITS.get(Engine.physics_ticks_per_second)
	return {
		director_tick_ms = ticks,
		spawn_ms = BenchStats.summarize(_spawn_ms),
		scripts_tick_ms = BenchStats.summarize(_scripts_ms),
		scripts_tick_with_spawn_ms = BenchStats.summarize(_scripts_with_spawn_ms),
		contacts = _contacts,
		kills = _kills,
		arrivals = _arrivals,
		active = {
			fight = fight,
			enemy_kinds = _enemy_kinds(),
			animation_trees = _animation_trees(),
			arena = "combat_room" if _room != null else "plain",
			enemies = 0 if director == null or player == null else director.context.opponents_of(player).size(),
			feedback_scripts = _feedback_scripts(),
			visuals = find_children("Visual", "", true, false).size(),
		},
		problems = problems,
	}


func bench_objections() -> Array[String]:
	var result: Array[String] = problems.duplicate()
	if _feedback_scripts().is_empty():
		result.append("no feedback was active, so the cost of effects and sound is missing")
	if _animation_trees() == 0:
		result.append("no AnimationTree was active, so the cost of animated bodies is missing")
	if fight == "encounter" and _arrivals == 0:
		result.append("nobody arrived during the measurement, so K-26 was not measured")
	if _contacts == 0:
		result.append("nobody was hit, so this was no fight")
	return result


## The whole room, because only it knows how its feedback is connected. Its own enemies leave.
func _use_room() -> void:
	_room = (load(ROOM) as PackedScene).instantiate()
	add_child(_room)
	var directors: Array[Node] = _room.find_children("*", "", true, false).filter(
		func(node: Node) -> bool: return node is CombatDirector)
	if directors.is_empty():
		_leave_room("no CombatDirector in it")
		return
	director = directors[0] as CombatDirector
	_room.call(&"clear_enemies")
	for actor: CombatActor in director.context.actors:
		if actor.team == CombatActor.Team.PLAYER:
			player = actor
	if player == null:
		_leave_room("no player in its director")
		return
	_arena = _room
	get_node("Arena").queue_free()


func _leave_room(reason: String) -> void:
	problems.append("%s cannot be used: %s" % [ROOM, reason])
	director = null
	_room.queue_free()
	_room = null


func _use_own_arena() -> void:
	director = make_director.call()
	director.defense_config = load(DEFENCE) as DefenseConfig
	add_child(director)
	player = make_player.call()
	if player == null:
		return
	if player.get(&"weapon") == null and ResourceLoader.exists(WEAPON):
		player.set(&"weapon", load(WEAPON))
	_arena.add_child(player)
	director.add_actor(player)


func _start_fight() -> void:
	# Timed here instead.
	director.set_physics_process(false)
	# Otherwise every run would be a different fight.
	director.context.random.seed = 1
	director.context.hit_resolved.connect(func(_event: HitEvent) -> void: _contacts += 1)
	var source := CrowdPlayerSource.new()
	source.player = player
	add_child(source)
	player.set(&"intent_source", source)
	# The fight must not end; the report is about cost, not about balance.
	player.health.maximum = 1.0e9
	player.health.refill()
	if fight == "encounter":
		_prepare_encounter()
		return
	for _i: int in ENEMIES:
		_spawn()


func _prepare_encounter() -> void:
	if not ResourceLoader.exists(ENCOUNTER) or not ResourceLoader.exists(ENCOUNTER_DATA):
		problems.append("no encounter in " + ENCOUNTER_DATA)
		return
	_encounter = (load(ENCOUNTER) as GDScript).new()
	_encounter.set(&"data", load(ENCOUNTER_DATA))
	_arena.add_child(_encounter)
	_encounter.set_physics_process(false)
	_encounter.connect(&"enemy_arrived", func(enemy: CombatActor) -> void:
		_arrivals += 1
		_has_arrived = true
		# The pool uses its enemies again.
		if not enemy.died.is_connected(_count_kill):
			enemy.died.connect(_count_kill))
	_encounter.call(&"prepare", director)


func _count_kill() -> void:
	_kills += 1


## Places take turns, so a run can be repeated.
func _spawn() -> void:
	var kinds: Array = FIGHTS[fight]
	var enemy: CombatActor = make_enemy.call(kinds[_next_place % kinds.size()])
	if enemy == null:
		return
	enemy.position = Vector3(0.0, 0.05, -RADIUS_M).rotated(Vector3.UP, TAU * _next_place / ENEMIES)
	_next_place += 1
	_arena.add_child(enemy)
	director.add_actor(enemy)
	_arrivals += 1
	enemy.died.connect(func() -> void:
		_kills += 1
		_respawns.append(_tick + RESPAWN_TICKS)
		get_tree().create_timer(CombatClock.frames_to_seconds(RESPAWN_TICKS)).timeout.connect(enemy.queue_free))


func _new_director() -> CombatDirector:
	return CombatDirector.new()


func _load_actor(path: String) -> CombatActor:
	if ResourceLoader.exists(path):
		var node: Node = (load(path) as PackedScene).instantiate()
		if node is CombatActor:
			return node as CombatActor
		node.free()
	var problem: String = "no CombatActor in " + path
	if problem not in problems:
		problems.append(problem)
	return null


## Scene -> how many are in the fight now.
func _enemy_kinds() -> Dictionary[String, int]:
	var result: Dictionary[String, int] = {}
	if director == null or player == null:
		return result
	for enemy: CombatActor in director.context.opponents_of(player):
		var kind: String = enemy.scene_file_path.get_file().get_basename()
		result[kind] = result.get(kind, 0) + 1
	return result


func _animation_trees() -> int:
	return get_tree().root.find_children("*", "AnimationTree", true, false).filter(
		func(tree: Node) -> bool: return (tree as AnimationTree).active).size()


func _feedback_scripts() -> Array[String]:
	var result: Array[String] = []
	for node: Node in get_tree().root.find_children("*", "", true, false):
		var script := node.get_script() as Script
		if script == null:
			continue
		var path: String = script.resource_path.trim_prefix("res://")
		if path not in result and FEEDBACK_FOLDERS.any(func(folder: String) -> bool: return path.begins_with(folder)):
			result.append(path)
	return result
