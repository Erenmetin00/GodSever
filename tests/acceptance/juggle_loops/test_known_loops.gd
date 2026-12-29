extends "res://tests/acceptance/support/phase_3/phase_3_case.gd"
## Loops that the juggle search has found, as real inputs (letters in JuggleLab), each move on its first legal frame,
## started 1.7 m away; the wall stands 2.6 m behind the enemy. They keep an enemy down for as long as one likes and are
## endless combos in the sense of I-27. Each must break by itself. Add new findings here, never take one out.

const DURATION: float = 1800.0
## An enemy that is caught again within one frame has not got up for anybody who watches, whatever the tick rate.
const LEAST_FREE: float = 1.0
## [enemy, wall, opening, cycle].
const LOOPS: Array[Array] = [
	["levy", false, "B", "B2A"], ["levy", false, "B", "B1A"], ["levy", false, "B2", "B1AB1"],
	["levy", true, "B1BHHB2BHAL", "B2BHAL"],
	["lancer", false, "BB1J", "HJJ."], ["lancer", true, "BB1J", "HJJ."],
	["shieldbearer", false, "1HB1ABTL1ABLT1AB", "TL1AB"], ["shieldbearer", true, "1HB1AB", "TL1AB"],
	["shieldbearer", true, "1HBTHB2AB", "HHBLB2AB"],
]

var _checked: int = 0
var _waiting: int = 0
var _lab: JuggleLab
var _free: float = 0.0
var _longest_free: float = 0.0
var _all_free: float = 0.0


func after_all() -> void:
	print("COVERAGE loops checked=%d waiting=%d of=%d" % [_checked, _waiting, cases().size()])


func test_loop_breaks(row: Array = use_parameters(CaseParts.mine(cases()))) -> void:
	if not needs([WEIGHT, CHARGE, CombatKit.ENEMIES % row[0]]):
		_waiting += 1
		return
	await at_rate(row[4])
	_lab = JuggleLab.new(self, CombatKit.game())
	_lab.enemy_name = row[0]
	_lab.has_wall = row[1]
	assert_true(await _lab.open())
	var what: String = "%s%s, %s then (%s) again and again, %d Hz" % [row[0], " at a wall" if row[1] else "", row[2], row[3], row[4]]
	_free = 0.0
	_longest_free = 0.0
	_all_free = 0.0
	for move: String in row[2]:
		_lab.play(move)
	_lab.bench().before_tick = _watch
	var from: int = _lab.bench().tick
	var rounds: int = 0
	var is_broken: bool = false
	var attacks_before: int = _attacks()
	while _frames_since(from) < DURATION and not is_broken:
		for move: String in row[3]:
			is_broken = is_broken or not _lab.play(move) or _longest_free >= LEAST_FREE
		rounds += 0 if is_broken else 1
	var frames: float = _frames_since(from)
	_lab.bench().before_tick = Callable()
	print("LOOP %s: %s after %df, %d rounds, enemy free %.1ff in all and %.1ff at most, %d attacks" % [
		what, "broken" if is_broken else "still going", frames, rounds, _all_free, _longest_free, _attacks() - attacks_before])
	if not is_broken:
		print("LOOP   first round: ", ", ".join(_presses(from)))
	_checked += 1
	assert_true(is_broken, what)
	assert_eq(_lab.finish(), [] as Array[String])


static func cases() -> Array:
	var result: Array = []
	for rate: int in RATES:
		for row: Array in LOOPS:
			result.append(row + [rate])
	return result


func _watch() -> void:
	# The first launcher may still be on its way.
	if _lab.is_bound() or _lab.down_frames <= 0.0:
		_free = 0.0
		return
	_free += CombatClock.frames_per_tick()
	_all_free += CombatClock.frames_per_tick()
	_longest_free = maxf(_longest_free, _free)


func _frames_since(tick: int) -> float:
	return (_lab.bench().tick - tick) * CombatClock.frames_per_tick()


func _attacks() -> int:
	return _lab.bench().starts_of(&"enemy").size()


## Actions of the first 300 frames with the frame on which they start.
func _presses(from: int) -> Array:
	return _lab.bench().starts_of(PLAYER).filter(func(start: Dictionary) -> bool:
		return start.tick >= from and start.tick < from + ticks(300.0)).map(func(start: Dictionary) -> String:
			return "%s %d" % [start.action, (start.tick - from) / ticks(1.0)])
