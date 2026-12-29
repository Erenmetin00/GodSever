extends "res://tests/acceptance/support/phase_3/phase_3_case.gd"
## Every encounter of the game can be completed, brings everyone it names, never more than eight at once, and can be
## started again (plan, Encounter contract; Boss Bible 12).

const FOLDER := "res://data/encounters"
const MAX_ACTIVE: int = 8
const LIMIT_TICKS: int = 6000

var _bench: CombatBench
var _encounter: Node
var _arrived: int = 0
var _completed: int = 0


func open(file: String) -> void:
	_bench = await duel(20.0)
	_bench.director.remove_actor(actor(_bench, "probe"))
	_bench.make_durable(_bench.player)
	_encounter = EncounterDriver.add(_bench, FOLDER.path_join(file))
	_encounter.connect(&"enemy_arrived", func(_enemy: Node) -> void: _arrived += 1)
	_encounter.connect(&"completed", func() -> void: _completed += 1)


func enemies() -> Array[CombatActor]:
	return _bench.director.context.opponents_of(_bench.player)


## One after the other dies, in the rhythm of `pause` ticks. Returns the most enemies at once.
func play(pause: int) -> int:
	_arrived = 0
	_completed = 0
	_encounter.call(&"start")
	var most: int = 0
	for i: int in LIMIT_TICKS:
		_bench.step()
		var living: Array[CombatActor] = enemies().filter(func(enemy: CombatActor) -> bool: return not enemy.is_dead())
		most = maxi(most, living.size())
		if i % pause == 0 and not living.is_empty():
			living[0].call(&"die_in_place")
		if _completed > 0:
			break
	# Whatever it does afterwards, it does not complete again.
	_bench.step(200)
	return most


func test_every_encounter_completes_and_restarts() -> void:
	if not needs([ENCOUNTER]):
		return
	var files: Array = Array(DirAccess.get_files_at(FOLDER)).filter(func(file: String) -> bool: return file.ends_with(".tres"))
	assert_gte(files.size(), 3)
	for file: String in files:
		await open(file)
		var wanted: int = load(FOLDER.path_join(file)).call(&"enemy_count")
		for pause: int in [1, 90, 400]:
			var most: int = play(pause)
			assert_eq(_completed, 1, "%s completed once, a death every %d ticks" % [file, pause])
			assert_eq(_arrived, wanted, "%s: everyone came" % file)
			assert_between(most, 1, MAX_ACTIVE)
			_encounter.call(&"reset")
			assert_eq(enemies().size(), 0, "%s: nobody is left after reset" % file)


func test_reset_in_the_middle() -> void:
	if not needs([ENCOUNTER]):
		return
	await open("encounter_lance_and_shield.tres")
	for moment: int in [1, 40, 77, 300]:
		_encounter.call(&"start")
		_bench.step(moment)
		_encounter.call(&"reset")
		assert_eq(enemies().size(), 0)
		assert_eq(_bench.director.context.tokens.count(), 0, "no token is left behind")
	play(60)
	assert_eq(_completed, 1)
