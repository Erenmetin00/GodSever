class_name DefenceMeasures extends FightMeasures
## Windows, rewards, stuns and recoveries of the player against real attacks.

const NORMAL := HitData.AttackClass.NORMAL
const FAR_M: float = 30.0


## What an attack does that arrives on each frame of a dash, frame by frame and tick by tick.
func dash_windows(is_air: bool) -> Array[String]:
	var length: int = 18 if is_air else 20
	var last_perfect: int = 6 if is_air else 7
	var last_iframe: int = 7 if is_air else 9
	for offset: int in ticks(length):
		var frame: int = offset / ticks(1) + 1
		var bench: CombatBench = await duel()
		if bench == null:
			return finish()
		if is_air:
			bench.source.tap(InputActions.JUMP)
		var contact: int = bench.tick + ticks(40)
		strike_at(bench, contact, ProbeActor.blast(39))
		bench.step(contact - offset - bench.tick)
		bench.source.tap(InputActions.DASH)
		bench.step(offset + 1)
		var expected: HitResult.Outcome = O.HIT
		if frame >= 2 and frame <= last_iframe:
			expected = O.PERFECT_DODGE if frame <= last_perfect else O.DODGED
		_expect_contact(bench, contact, expected, "%s dash frame %d" % ["air" if is_air else "ground", frame])
		drop(bench)
	return finish()


func guard_windows(attack: HitData.AttackClass) -> Array[String]:
	for offset: int in ticks(12):
		var frame: int = offset / ticks(1) + 1
		var bench: CombatBench = await duel()
		if bench == null:
			return finish()
		_guard_against(bench, attack, offset)
		var expected: HitResult.Outcome = _guard_outcome(attack, frame)
		_expect_contact(bench, bench.tick - 1, expected, "%s on guard frame %d" % [DefenceMatrix._class_name(attack), frame])
		if not bench.hits.is_empty():
			var share: float = {O.PERFECT_PARRY: 0.0, O.HIT: 1.0}.get(expected, 0.3)
			expect(bench.hits[0].damage, 10.0 * share, "damage on guard frame %d" % frame)
		drop(bench)
	return finish()


## Perfect dodge: 10 Ichor, Riposte, attacker at 30 % for 24 frames. Perfect parry: 15 Ichor, Riposte, 8f hitstop.
func rewards() -> Array[String]:
	var dodge: CombatBench = await duel()
	var parry: CombatBench = await duel()
	if dodge == null or parry == null:
		return finish()
	strike_at(dodge, dodge.tick + ticks(20), ProbeActor.blast(15))
	dodge.step(ticks(11))
	dodge.source.tap(InputActions.DASH)
	dodge.step(ticks(3) + 1)
	if _expect_contact(dodge, dodge.tick - 1, O.PERFECT_DODGE, "dodge"):
		expect(dodge.hits[0].ichor, 10.0, "Ichor for a perfect dodge")
		expect(dodge.player.defense.has_riposte(), true, "Riposte after a perfect dodge")
		dodge.step(ticks(26))
		var slowed: PackedFloat64Array = dodge.frames[&"probe"].slice(dodge.hits[0].tick + 1)
		for i: int in ticks(26):
			var speed: float = 0.3 if i < ticks(24) else 1.0
			if not expect(slowed[i], speed * CombatClock.frames_per_tick(), "attacker's frames, tick %d after the dodge" % i):
				break
	_guard_against(parry, NORMAL, ticks(4))
	if _expect_contact(parry, parry.tick - 1, O.PERFECT_PARRY, "parry"):
		expect(parry.hits[0].ichor, 15.0, "Ichor for a perfect parry")
		expect(parry.player.defense.has_riposte(), true, "Riposte after a perfect parry")
		parry.step(ticks(9))
		for actor: StringName in [PLAYER, &"probe"]:
			expect(parry.frames[actor].slice(-ticks(9)).count(0.0), ticks(8), "frozen ticks of %s after a parry" % actor)
	return finish()


## Own frames between a hit and the first attack, with light pressed on every frame.
func stun(reaction: HitData.Reaction, expected: float) -> Array[String]:
	var bench: CombatBench = await duel()
	if bench == null:
		return finish()
	if reaction == HitData.Reaction.GUARD_BREAK:
		_guard_against(bench, HitData.AttackClass.CRUSHING, ticks(10))
		bench.source.release(InputActions.GUARD)
	else:
		strike_at(bench, bench.tick + ticks(20), ProbeActor.blast(15, NORMAL, reaction))
		bench.step(ticks(14) + 1)
	if not expect(bench.hits.size(), 1, "contacts"):
		return finish()
	expect(bench.hits[0].reaction, reaction, "reaction")
	expect(_first_attack(bench) - bench.hits[0].defender_local - CombatClock.frames_per_tick(), expected,
		"own frames without control after %s" % HitData.Reaction.find_key(reaction))
	return finish()


## 16f recovery after letting go, none after a successful parry.
func guard_release(after_parry: bool) -> Array[String]:
	var bench: CombatBench = await duel()
	if bench == null:
		return finish()
	if after_parry:
		_guard_against(bench, NORMAL, ticks(4))
	else:
		bench.source.hold(InputActions.GUARD)
		bench.step(ticks(12))
	bench.source.release(InputActions.GUARD)
	var released: float = bench.local_time(PLAYER)
	expect(_first_attack(bench) - released, 0.0 if after_parry else 16.0,
		"frames of recovery, %s" % ("parried" if after_parry else "plain guard"))
	return finish()


## Third dash in a row: `pause` frames between the end of the second and the third. Outcome on its frame 4.
func third_dash(pause: int, dodges_second: bool) -> Array[String]:
	var bench: CombatBench = await duel()
	if bench == null:
		return finish()
	var third: int = bench.tick + ticks(40 + pause)
	var second: int = third - ticks(20 + pause)
	# Presses go into the buffer shortly before the running dash ends.
	var presses: Array[int] = [second - ticks(20), second - ticks(4), third - (0 if pause > 0 else ticks(4))]
	var blast: ActionData = ProbeActor.blast(10, NORMAL, HitData.Reaction.NONE, 10.0, FAR_M)
	if dodges_second:
		# Another attacker, because a perfect dodge slows the one it answers.
		bench.add(kit.probe(), &"other", Vector3(3.0, 0.0, 0.0))
	while bench.tick <= third + ticks(3):
		if bench.tick in presses:
			bench.source.tap(InputActions.DASH)
		if bench.tick == second + ticks(4 - 9) and dodges_second:
			strike_at(bench, second + ticks(4), blast, &"other")
		if bench.tick == third + ticks(3 - 9):
			strike_at(bench, third + ticks(3), blast)
		bench.step()
	var has_iframes: bool = dodges_second or pause + 20 >= 40
	if dodges_second and expect(bench.hits.size(), 2, "contacts"):
		expect(bench.hits[0].outcome, O.PERFECT_DODGE, "second dash")
	if not bench.hits.is_empty():
		expect(bench.hits[-1].outcome, O.PERFECT_DODGE if has_iframes else O.HIT,
			"third dash %df after the second%s" % [pause + 20, ", counter cleared" if dodges_second else ""])
	else:
		findings.append("third dash: no contact")
	return finish()


## The attacks of a real enemy: when does it hit, and do parry and guard work on exactly these frames?
func real_enemy(scene: String) -> Array[String]:
	var idle: CombatBench = await arena(scene, 1.8)
	if idle == null:
		return finish()
	if not idle.step_until(func() -> bool: return not idle.hits_on(PLAYER).is_empty(), ticks(1200)):
		findings.append("%s does not hit a player who stands in front of it for 20 s" % scene)
		return finish()
	var hit: Dictionary = idle.hits_on(PLAYER)[0]
	var start: Dictionary = idle.starts_of(StringName(scene))[-1]
	expect(hit.local - start.local >= 24.0, true, "%s: telegraph of %s frames is at least 24" % [scene, hit.local - start.local])
	expect(hit.damage <= 350.0, true, "%s: damage %s is at most 350" % [scene, hit.damage])
	for frame: int in [2, 3, 8, 9]:
		var bench: CombatBench = await arena(scene, 1.8)
		bench.step(hit.tick - ticks(frame - 1) - bench.tick)
		bench.source.hold(InputActions.GUARD)
		bench.step(hit.tick + 1 - bench.tick)
		_expect_contact(bench, hit.tick, _guard_outcome(hit.attack_class, frame), "%s on guard frame %d" % [scene, frame])
	return finish()


## Combat Design 7.3 and 7.4.
static func _guard_outcome(attack: HitData.AttackClass, frame: int) -> HitResult.Outcome:
	if frame < 3 or attack == HitData.AttackClass.UNPARRYABLE:
		return O.HIT
	if frame <= 8:
		return O.PERFECT_PARRY
	return O.GUARDED if attack == NORMAL else O.GUARD_BROKEN


## Guard pressed so that the hit arrives `offset` ticks after the tick of the press. Ends after the contact.
func _guard_against(bench: CombatBench, attack: HitData.AttackClass, offset: int) -> void:
	var contact: int = bench.tick + ticks(30)
	strike_at(bench, contact, ProbeActor.blast(25, attack))
	bench.step(contact - offset - bench.tick)
	bench.source.hold(InputActions.GUARD)
	bench.step(offset + 1)


func _expect_contact(bench: CombatBench, at_tick: int, expected: HitResult.Outcome, what: String) -> bool:
	if bench.hits.size() != 1:
		findings.append("%s: %d contacts" % [what, bench.hits.size()])
		return false
	expect(bench.hits[0].tick, at_tick, "%s: tick of the contact" % what)
	return expect(DefenceMatrix.outcome_name(bench.hits[0].outcome), DefenceMatrix.outcome_name(expected), what)


## Own time at which the first attack starts while light is pressed on every tick.
func _first_attack(bench: CombatBench) -> float:
	for _i: int in ticks(120):
		bench.source.tap(InputActions.LIGHT)
		bench.step()
		if not bench.starts_of(PLAYER).is_empty():
			return bench.starts_of(PLAYER)[0].local
	return INF
