class_name DefenceMatrix extends RefCounted
## Every defence state against every attack class, written from Combat Design 6.1, 6.2, 7.2 to 7.6.
## Works on any resolver, so that the matrix itself can be tested with a correct and with spoiled ones.

const POWER: float = 100.0
const STAGGER: float = 10.0
const HITSTOP: int = 6
const CLASSES: Array[HitData.AttackClass] = [
	HitData.AttackClass.NORMAL, HitData.AttackClass.CRUSHING,
	HitData.AttackClass.UNPARRYABLE, HitData.AttackClass.CLASH,
]
const PARRY := HitResult.Outcome.PERFECT_PARRY
const HIT := HitResult.Outcome.HIT

## Fields of HitResult that every row must name. "resolve_damage" only matters for bosses but is part of the contract.
const NOTHING: Dictionary[String, float] = {
	damage = 0.0, stagger = 0.0, reaction = HitData.Reaction.NONE, reaction_frames = 0.0, hitstop_frames = 0.0,
	ichor = 0.0, resolve_damage = 0.0, attacker_slow = 1.0, attacker_slow_frames = 0.0,
}


## Combinations that gave something else than the design says. Empty = correct.
static func check(resolve: Callable, config: DefenseConfig) -> Array[String]:
	var findings: Array[String] = []
	for attack: HitData.AttackClass in CLASSES:
		for row: Array in _rows(attack):
			var result: HitResult = resolve.call(request(attack), row[1], config)
			findings.append_array(compare("%s against %s" % [_class_name(attack), row[0]], result, row[2]))
	return findings


static func request(attack: HitData.AttackClass) -> HitRequest:
	var hit := HitData.new()
	hit.power = POWER
	hit.stagger = STAGGER
	hit.attack_class = attack
	hit.hitstop_frames = HITSTOP
	hit.reaction = HitData.Reaction.STUMBLE
	var result := HitRequest.new()
	result.hit = hit
	return result


static func compare(name: String, result: HitResult, expected: Dictionary) -> Array[String]:
	var findings: Array[String] = []
	for field: String in expected:
		if field == "outcomes":
			if result.outcome not in expected.outcomes:
				findings.append("%s: outcome %s" % [name, outcome_name(result.outcome)])
		elif not is_equal_approx(float(result.get(field)), float(expected[field])):
			findings.append("%s: %s is %s, expected %s" % [name, field, result.get(field), expected[field]])
	return findings


static func outcome_name(outcome: HitResult.Outcome) -> String:
	return HitResult.Outcome.find_key(outcome)


## [name, DefenceState, expected fields] for one attack class.
static func _rows(attack: HitData.AttackClass) -> Array[Array]:
	var rows: Array[Array] = [["nothing", DefenceState.new(), _clean_hit()]]
	for frame: int in range(1, 21):
		rows.append(["ground dash frame %d" % frame, _dodge(DefenceState.Dodge.GROUND, frame), _dodged(frame, 7, 9)])
	for frame: int in range(1, 19):
		rows.append(["air dash frame %d" % frame, _dodge(DefenceState.Dodge.AIR, frame), _dodged(frame, 6, 7)])
	for frame: int in range(1, 13):
		rows.append(["guard frame %d" % frame, _guard(frame, false), _guarded(attack, frame, 8)])
		rows.append(["narrowed guard frame %d" % frame, _guard(frame, true), _guarded(attack, frame, 5)])
	rows.append_array(_armour_rows())
	rows.append_array(_special_rows())
	return rows


static func _armour_rows() -> Array[Array]:
	var rows: Array[Array] = []
	for armour: HitData.Reaction in [HitData.Reaction.FLINCH, HitData.Reaction.STUMBLE, HitData.Reaction.KNOCKDOWN]:
		var state := DefenceState.new()
		state.armour = armour
		# The attack causes STUMBLE. Armour hides the reaction, never the damage.
		var expected: Dictionary = _clean_hit()
		if armour >= HitData.Reaction.STUMBLE:
			expected.merge({reaction = HitData.Reaction.NONE, reaction_frames = 0.0}, true)
		rows.append(["armour %s" % HitData.Reaction.find_key(armour), state, expected])
	return rows


static func _special_rows() -> Array[Array]:
	var broken := DefenceState.new()
	broken.is_broken = true
	var rows: Array[Array] = [["broken", broken, _with(_clean_hit(), {damage = POWER * 1.25})]]
	# Dead and immune win over everything else, also over a dodge or parry that would give a reward.
	for overlay: DefenceState in [DefenceState.new(), _dodge(DefenceState.Dodge.GROUND, 4), _guard(5, false), _guard(12, false)]:
		for field: String in ["is_dead", "is_immune"]:
			var state: DefenceState = copy(overlay)
			state.set(field, true)
			rows.append(["%s (dodge %d, guard %d)" % [field, state.dodge_frame, state.guard_frame], state,
				_with(NOTHING, {outcomes = [HitResult.Outcome.IGNORED]})])
	return rows


static func copy(state: DefenceState) -> DefenceState:
	var result := DefenceState.new()
	for field: String in ["is_dead", "is_immune", "dodge", "dodge_frame", "guard_frame", "is_parry_narrowed",
			"armour", "is_broken", "resist"]:
		result.set(field, state.get(field))
	return result


static func _dodge(kind: DefenceState.Dodge, frame: int) -> DefenceState:
	var state := DefenceState.new()
	state.dodge = kind
	state.dodge_frame = frame
	return state


static func _guard(frame: int, narrowed: bool) -> DefenceState:
	var state := DefenceState.new()
	state.guard_frame = frame
	state.is_parry_narrowed = narrowed
	return state


static func _clean_hit() -> Dictionary:
	return _with(NOTHING, {outcomes = [HIT], damage = POWER, stagger = STAGGER, hitstop_frames = HITSTOP,
		reaction = HitData.Reaction.STUMBLE, reaction_frames = 24.0})


## All four classes can be dodged. I-frames start on 2; the perfect part ends earlier than the i-frames.
static func _dodged(frame: int, last_perfect: int, last_iframe: int) -> Dictionary:
	if frame < 2 or frame > last_iframe:
		return _clean_hit()
	if frame > last_perfect:
		return _with(NOTHING, {outcomes = [HitResult.Outcome.DODGED]})
	return _with(NOTHING, {outcomes = [HitResult.Outcome.PERFECT_DODGE], ichor = 10.0,
		attacker_slow = 0.3, attacker_slow_frames = 24.0})


static func _guarded(attack: HitData.AttackClass, frame: int, last_parry: int) -> Dictionary:
	if frame < 3 or attack == HitData.AttackClass.UNPARRYABLE:
		return _clean_hit()
	if frame <= last_parry:
		var resolve: float = 80.0 if attack == HitData.AttackClass.CLASH else 40.0
		return _with(NOTHING, {outcomes = [PARRY], ichor = 15.0, resolve_damage = resolve, hitstop_frames = 8.0})
	var held: Dictionary = _held_guard(attack)
	if frame >= 9:
		return held
	# Frames 6 to 8 after a narrowed window: Combat Design 7.3 only says that they no longer parry, not whether
	# they already guard. Both readings are accepted here until the design decides; a parry is not.
	return {outcomes = [HIT] + held.outcomes, ichor = 0.0, resolve_damage = 0.0}


## The hitstop of a guarded hit and the stagger it leaves are not in the design, so they are not compared.
static func _held_guard(attack: HitData.AttackClass) -> Dictionary:
	var expected: Dictionary = {outcomes = [HitResult.Outcome.GUARDED], damage = POWER * 0.3, ichor = 0.0,
		resolve_damage = 0.0, reaction = HitData.Reaction.NONE, reaction_frames = 0.0, attacker_slow = 1.0}
	if attack == HitData.AttackClass.NORMAL:
		return expected
	return _with(expected, {outcomes = [HitResult.Outcome.GUARD_BROKEN],
		reaction = HitData.Reaction.GUARD_BREAK, reaction_frames = 40.0})


static func _with(base: Dictionary, changes: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	result.merge(base)
	result.merge(changes, true)
	return result


static func _class_name(attack: HitData.AttackClass) -> String:
	return HitData.AttackClass.find_key(attack)
