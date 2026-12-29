class_name OffenceMeasures extends FightMeasures
## Strings, hitstop, buffering, Riposte and air pursuit with the player and the Greatsword.

const STRING: Array[StringName] = [&"l1", &"l2", &"l3", &"l4"]
const LOOSE_DISTANCE: float = 1.8
## A calm player presses this many frames before the next attack may start; well inside the 10f buffer.
const PRESS_EARLY: int = 5

var table: Dictionary[StringName, Dictionary] = WeaponBible.greatsword()
## A real swing enters the active frames from the side and crosses a target in the middle up to this much later.
## The fakes strike at once and are judged exactly, so that a late scanner is still caught.
var swing_frames: float = 0.0
## Beyond the dash itself, because a dash passes through enemies. The dash of the fakes is shorter.
var dash_distance: float = 3.0


func light_string() -> Array[String]:
	var bench: CombatBench = await arena("training_dummy")
	if bench == null:
		return finish()
	play_string(bench)
	var starts: Array[Dictionary] = bench.starts_of(PLAYER)
	expect(bench.hits.map(func(h: Dictionary) -> StringName: return h.action), [&"gs_l1", &"gs_l2", &"gs_l3", &"gs_l4"],
		"hits of the string")
	expect(starts.size(), 4, "started actions")
	for i: int in mini(mini(starts.size(), bench.hits.size()), 4):
		_check_hit(bench, bench.hits[i], STRING[i])
		if i > 0:
			expect(starts[i].local - starts[i - 1].local, table[STRING[i - 1]].cancel - 1.0,
				"%s starts on the Cancel frame, own frames since the last start" % STRING[i])
	return finish()


## One light string from standing. Returns when the last action is over.
func play_string(bench: CombatBench) -> void:
	bench.source.tap(InputActions.LIGHT)
	bench.step()
	expect(bench.starts_of(PLAYER).size(), 1, "attack starts in the tick after the press")
	var pressed_in: int = 0
	for _i: int in ticks(200):
		var count: int = bench.starts_of(PLAYER).size()
		var slot: StringName = STRING[clampi(count - 1, 0, 3)]
		if count > pressed_in and count < 4 and bench.player.runner.elapsed >= table[slot].cancel - PRESS_EARLY - 1:
			bench.source.tap(InputActions.LIGHT)
			pressed_in = count
		bench.step()
		if not bench.player.runner.is_running() or bench.player.runner.is_complete():
			return


## Neutral heavy, launcher and dash attack.
func single_attack(slot: StringName) -> Array[String]:
	var bench: CombatBench = await arena("training_dummy", dash_distance if slot == &"dl" else LOOSE_DISTANCE)
	if bench == null:
		return finish()
	match slot:
		&"h":
			bench.source.tap(InputActions.HEAVY)
		&"bh":
			bench.source.tap(InputActions.HEAVY, BufferedInput.Direction.BACK)
		&"dl":
			bench.source.move_world = Vector3.FORWARD
			bench.source.tap(InputActions.DASH)
			bench.step(ticks(5))
			bench.source.tap(InputActions.LIGHT)
	bench.step(ticks(60))
	expect(bench.starts_of(PLAYER).map(func(s: Dictionary) -> StringName: return s.action), [StringName("gs_" + slot)], "started")
	if expect(bench.hits.size(), 1, "%s: contacts" % slot):
		_check_hit(bench, bench.hits[0], slot)
	return finish()


## Numbers of the table, the first active frame, and the freeze of both actors.
func _check_hit(bench: CombatBench, hit: Dictionary, slot: StringName) -> void:
	expect(hit.outcome, O.HIT, "%s: outcome" % slot)
	expect(hit.damage, table[slot].power, "%s: damage" % slot)
	expect(hit.stagger, table[slot].stagger, "%s: stagger" % slot)
	expect_soon(hit.elapsed, table[slot].startup + CombatClock.frames_per_tick(), "%s: played frames at the hit" % slot)
	if slot not in [&"l4", &"dl"]:
		# Combat Design 6.2. Whether L4 counts as light or heavy is not said there; for the dash attack neither.
		expect(hit.hitstop, {h = 6.0, bh = 7.0}.get(slot, 3.0), "%s: hitstop" % slot)
	for actor: StringName in [hit.attacker, hit.defender]:
		var seen: int = 0
		while bench.frames[actor][hit.tick + 1 + seen] == 0.0:
			seen += 1
		expect(seen, ticks(roundi(hit.hitstop)), "%s: frozen ticks of %s" % [slot, actor])
		expect(bench.frames[actor][hit.tick] > 0.0, true, "%s: %s still moves in the tick of the hit" % [slot, actor])


func expect_soon(actual: float, first: float, what: String) -> void:
	expect(clampf(actual, first, first + swing_frames), actual, "%s, from %s to %s" % [what, first, first + swing_frames])


## Random light, dash and guard presses while both actors are frozen must act on the first legal frame.
func presses_in_hitstop(first_seed: int, count: int) -> Array[String]:
	for number: int in range(first_seed, first_seed + count):
		var random := RandomNumberGenerator.new()
		random.seed = number
		var bench: CombatBench = await arena("training_dummy")
		if bench == null:
			return finish()
		var step: int = random.randi_range(0, 2)
		if not _reach_hit_of(bench, step):
			findings.append("seed %d: no hit %d" % [number, step + 1])
			continue
		var late: int = random.randi_range(0, ticks(3) - 1)
		var press: StringName = [InputActions.LIGHT, InputActions.DASH, InputActions.GUARD][random.randi_range(0, 2)]
		bench.step(late)
		if press == InputActions.GUARD:
			bench.source.hold(press)
		else:
			bench.source.tap(press)
		var row: Dictionary = table[STRING[step]]
		var legal: int = row.cancel if press == InputActions.LIGHT else row.startup + row.active + 1
		expect(_own_frames_until(bench, press, step), legal - 1.0,
			"seed %d: %s pressed %d ticks into the hitstop of %s, own frames until it acts" % [number, press, late, STRING[step]])
	return finish()


func _reach_hit_of(bench: CombatBench, step: int) -> bool:
	bench.source.tap(InputActions.LIGHT)
	for i: int in step + 1:
		if not bench.step_until(func() -> bool: return bench.hits.size() == i + 1, ticks(60)):
			return false
		if i < step:
			bench.step(ticks(5))
			bench.source.tap(InputActions.LIGHT)
	return true


## From the start of string action `step` to the first frame of the pressed action. INF = the press was lost.
func _own_frames_until(bench: CombatBench, press: StringName, step: int) -> float:
	var began: float = bench.starts_of(PLAYER)[step].local
	for _i: int in ticks(40):
		var before: float = bench.local_time(PLAYER)
		bench.step()
		var state: DefenceState = bench.player.defense.snapshot()
		var acts: bool = bench.starts_of(PLAYER).size() > step + 1
		if press == InputActions.DASH:
			acts = state.dodge != DefenceState.Dodge.NONE
		elif press == InputActions.GUARD:
			acts = state.guard_frame > 0
		if acts:
			return before - began
	return INF


## After a perfect parry the next attack has half its startup, rounded up, and 1.5 times the stagger, once.
func riposte(slot: StringName) -> Array[String]:
	var bench: CombatBench = await duel()
	if bench == null:
		return finish()
	strike_at(bench, bench.tick + ticks(20), ProbeActor.blast(15))
	bench.step(ticks(14) - ticks(3))
	bench.source.hold(InputActions.GUARD)
	bench.step(ticks(4))
	bench.source.release(InputActions.GUARD)
	bench.step(ticks(9))
	var direction := BufferedInput.Direction.BACK if slot == &"bh" else BufferedInput.Direction.NEUTRAL
	var press: StringName = InputActions.LIGHT if slot == &"l1" else InputActions.HEAVY
	for expected: Array in [[ceili(table[slot].startup / 2.0), 1.5], [table[slot].startup, 1.0]]:
		var before: int = bench.hits.size()
		bench.source.tap(press, direction)
		bench.step_until(func() -> bool: return bench.hits.size() > before, ticks(60))
		if not expect(bench.hits.size(), before + 1, "%s after a parry: contacts" % slot):
			break
		var start: Dictionary = bench.starts_of(PLAYER)[-1]
		expect_soon(bench.hits[-1].local - start.local, float(expected[0]), "%s: frames of startup" % slot)
		expect(bench.hits[-1].stagger, table[slot].stagger * expected[1], "%s: stagger" % slot)
		expect(bench.hits[-1].damage, table[slot].power, "%s: damage" % slot)
		bench.step(ticks(75))
	return finish()


## Launcher, jump as soon as it hit, then three aerial lights. Returns the actions that hit, in order.
func pursuit(press_after_jump: int) -> Array[StringName]:
	var bench: CombatBench = await arena("levy", 1.6)
	if bench == null:
		return []
	bench.source.lock_target = bench.director.context.actors[1]
	bench.source.tap(InputActions.HEAVY, BufferedInput.Direction.BACK)
	bench.step_until(func() -> bool: return not bench.hits_on(&"levy").is_empty(), ticks(40))
	bench.source.tap(InputActions.JUMP)
	bench.step_until(func() -> bool: return bench.player.velocity.y > 5.0, ticks(30))
	bench.step(ticks(press_after_jump))
	for _press: int in 3:
		var before: int = bench.starts_of(PLAYER).size()
		bench.source.tap(InputActions.LIGHT)
		bench.step_until(func() -> bool: return bench.starts_of(PLAYER).size() > before, ticks(12))
		bench.step(ticks(15))
	bench.step(ticks(20))
	var result: Array[StringName] = []
	for hit: Dictionary in bench.hits_on(&"levy"):
		if hit.outcome == O.HIT:
			result.append(hit.action)
			var row: Dictionary = table[StringName(String(hit.action).trim_prefix("gs_"))]
			expect(hit.damage, row.power, "%s: damage" % hit.action)
	return result


## The finisher knocks the dummy down and away; the formula assumes a target that every string reaches.
func _put_back(bench: CombatBench) -> void:
	var dummy: CombatActor = bench.director.context.actors[1]
	if dummy.has_method(&"respawn"):
		dummy.call(&"respawn", Transform3D(Basis(Vector3.UP, PI), bench.player.global_position + Vector3.FORWARD * LOOSE_DISTANCE))
		dummy.force_update_transform()


## Damage per second of repeated strings: {own time without hitstop, real time}.
func string_dps(strings: int) -> Dictionary:
	var bench: CombatBench = await arena("training_dummy")
	if bench == null:
		return {}
	var from_local: float = bench.local_time(PLAYER)
	var from_tick: int = bench.tick
	for _i: int in strings:
		bench.starts.clear()
		_put_back(bench)
		play_string(bench)
	var damage: float = 0.0
	for hit: Dictionary in bench.hits:
		damage += hit.damage
	return {
		own = damage / CombatClock.frames_to_seconds(bench.local_time(PLAYER) - from_local),
		real = damage / (float(bench.tick - from_tick) / Engine.physics_ticks_per_second),
		damage = damage,
	}
