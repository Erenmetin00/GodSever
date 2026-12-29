class_name Encounter extends Node3D
## Runs the waves of an EncounterData in the arena of a CombatDirector.
##
## Use: put it where the middle of the fight is, call prepare() while the level loads, start() when the fight begins
## and reset() after a defeat. Call reset() between ticks, not from inside a hit or death signal.

signal started
## From 1.
signal wave_started(number: int)
signal enemy_arrived(enemy: Enemy)
## Everyone is dead. The bodies still lie there for a moment.
signal completed

enum Phase { UNPREPARED, READY, RUNNING, COMPLETED }

## Boss Bible 12: active regular enemies, the ones of the room included.
const MAX_ACTIVE: int = 8

@export var data: EncounterData
## Dead bodies stay this long, in real frames.
@export var body_frames: float = 90.0

var _phase: Phase = Phase.UNPREPARED
var _director: CombatDirector
var _pool: EncounterPool
var _alive: Array[Enemy] = []
var _bodies: Dictionary[Enemy, float] = {}
var _waves_begun: int = 0
## Frames since the last wave was called, including its pause.
var _wave_frames: float = 0.0
var _due: Array[EncounterSpawn] = []
var _announced: int = 0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _pool != null:
		_pool.free_resting()


## Creates every enemy of the encounter. Slow on purpose: belongs into loading, not into a fight.
func prepare(director: CombatDirector) -> void:
	if _phase != Phase.UNPREPARED:
		return
	_director = director
	_pool = EncounterPool.new(self)
	for wave: EncounterWave in data.waves:
		for spawn: EncounterSpawn in wave.spawns:
			_pool.prepare(spawn.scene)
	_phase = Phase.READY


func start() -> void:
	if _phase == Phase.UNPREPARED:
		push_error("Encounter %s was not prepared" % name)
		return
	if _phase != Phase.READY:
		return
	_phase = Phase.RUNNING
	started.emit()
	_call_wave()


## Everyone leaves at once; start() begins with the first wave again.
func reset() -> void:
	if _phase == Phase.UNPREPARED:
		return
	for enemy: Enemy in _alive + _bodies.keys():
		_pool.give_back(enemy)
	_alive.clear()
	_bodies.clear()
	_due.clear()
	_waves_begun = 0
	_announced = 0
	_wave_frames = 0.0
	_phase = Phase.READY


func phase() -> Phase:
	return _phase


func alive() -> Array[Enemy]:
	return _alive.duplicate()


## Living enemies and those of the called waves that have not arrived.
func remaining() -> int:
	return _alive.size() + _due.size()


func _physics_process(_delta: float) -> void:
	var frames: float = CombatClock.frames_per_tick()
	_clear_bodies(frames)
	if _phase != Phase.RUNNING:
		return
	_note_deaths()
	_wave_frames += frames
	var has_more: bool = _waves_begun < data.waves.size()
	if has_more and remaining() <= data.waves[_waves_begun].begins_at_left:
		_call_wave()
	elif not has_more and remaining() == 0:
		_phase = Phase.COMPLETED
		completed.emit()
		return
	_bring_next()


func _call_wave() -> void:
	var wave: EncounterWave = data.waves[_waves_begun]
	_waves_begun += 1
	_wave_frames = 0.0
	for spawn: EncounterSpawn in wave.spawns:
		_due.append(spawn)


## At most one per tick, so that the cost of several never falls into the same one.
func _bring_next() -> void:
	var wave: EncounterWave = data.waves[_waves_begun - 1]
	if _wave_frames < wave.pause_frames:
		return
	if _announced < _waves_begun:
		_announced = _waves_begun
		wave_started.emit(_waves_begun)
	if active_in_arena() >= MAX_ACTIVE:
		return
	for spawn: EncounterSpawn in _due:
		# What is left of an earlier wave has waited long enough.
		if spawn not in wave.spawns or _wave_frames >= wave.pause_frames + spawn.delay_frames:
			_bring(spawn)
			return


func _bring(spawn: EncounterSpawn) -> void:
	var place: Vector3 = global_transform * spawn.place
	var to_middle: Vector3 = global_position - place
	to_middle.y = 0.0
	var facing: Basis = Basis.IDENTITY if to_middle.is_zero_approx() else Basis.looking_at(to_middle)
	var enemy: Enemy = _pool.take(spawn.scene, Transform3D(facing, place))
	_due.erase(spawn)
	_alive.append(enemy)
	_director.add_actor(enemy)
	enemy_arrived.emit(enemy)


## Everyone who fights Kael in this arena, whoever brought them.
func active_in_arena() -> int:
	var count: int = 0
	for actor: CombatActor in _director.context.actors:
		if actor.team == CombatActor.Team.ENEMY and not actor.is_dead():
			count += 1
	return count


func _note_deaths() -> void:
	for enemy: Enemy in _alive.duplicate():
		if enemy.is_dead():
			_alive.erase(enemy)
			_bodies[enemy] = 0.0


func _clear_bodies(frames: float) -> void:
	for enemy: Enemy in _bodies.keys():
		_bodies[enemy] += frames
		if _bodies[enemy] >= body_frames:
			_bodies.erase(enemy)
			_pool.give_back(enemy)
