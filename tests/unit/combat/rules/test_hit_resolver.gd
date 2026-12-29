extends GutTest
## Every defence state against every attack class, and every edge of every window (QA Test Strategy 4).

const O := HitResult.Outcome
const A := HitData.AttackClass
const R := HitData.Reaction
const D := DefenceState.Dodge
const CLASSES: Array[A] = [A.NORMAL, A.CRUSHING, A.UNPARRYABLE, A.CLASH]
const POWER: float = 100.0
const STAGGER: float = 20.0
const HITSTOP: int = 6

## State -> [fields of DefenceState, outcome for NORMAL, CRUSHING, UNPARRYABLE, CLASH].
const TABLE: Dictionary[String, Array] = {
	"open": [{}, O.HIT, O.HIT, O.HIT, O.HIT],
	"dead": [{is_dead = true}, O.IGNORED, O.IGNORED, O.IGNORED, O.IGNORED],
	"immune": [{is_immune = true}, O.IGNORED, O.IGNORED, O.IGNORED, O.IGNORED],
	"broken": [{is_broken = true}, O.HIT, O.HIT, O.HIT, O.HIT],
	"armoured": [{armour = R.LAUNCH}, O.HIT, O.HIT, O.HIT, O.HIT],
	"ground dodge, perfect": [{dodge = D.GROUND, dodge_frame = 4},
		O.PERFECT_DODGE, O.PERFECT_DODGE, O.PERFECT_DODGE, O.PERFECT_DODGE],
	"ground dodge, late": [{dodge = D.GROUND, dodge_frame = 9}, O.DODGED, O.DODGED, O.DODGED, O.DODGED],
	"ground dodge, over": [{dodge = D.GROUND, dodge_frame = 10}, O.HIT, O.HIT, O.HIT, O.HIT],
	"air dodge, perfect": [{dodge = D.AIR, dodge_frame = 4},
		O.PERFECT_DODGE, O.PERFECT_DODGE, O.PERFECT_DODGE, O.PERFECT_DODGE],
	"air dodge, late": [{dodge = D.AIR, dodge_frame = 7}, O.DODGED, O.DODGED, O.DODGED, O.DODGED],
	"air dodge, over": [{dodge = D.AIR, dodge_frame = 8}, O.HIT, O.HIT, O.HIT, O.HIT],
	"guard startup": [{guard_frame = 1}, O.HIT, O.HIT, O.HIT, O.HIT],
	"parry": [{guard_frame = 5}, O.PERFECT_PARRY, O.PERFECT_PARRY, O.HIT, O.PERFECT_PARRY],
	"narrow parry": [{guard_frame = 5, is_parry_narrowed = true},
		O.PERFECT_PARRY, O.PERFECT_PARRY, O.HIT, O.PERFECT_PARRY],
	"guard": [{guard_frame = 30}, O.GUARDED, O.GUARD_BROKEN, O.HIT, O.GUARD_BROKEN],
	"narrow guard": [{guard_frame = 30, is_parry_narrowed = true},
		O.GUARDED, O.GUARD_BROKEN, O.HIT, O.GUARD_BROKEN],
	"guard with armour": [{guard_frame = 30, armour = R.LAUNCH},
		O.GUARDED, O.GUARD_BROKEN, O.HIT, O.GUARD_BROKEN],
	"dead while dodging": [{is_dead = true, dodge = D.GROUND, dodge_frame = 4},
		O.IGNORED, O.IGNORED, O.IGNORED, O.IGNORED],
	"immune while parrying": [{is_immune = true, guard_frame = 5}, O.IGNORED, O.IGNORED, O.IGNORED, O.IGNORED],
	"dodge before parry": [{dodge = D.GROUND, dodge_frame = 4, guard_frame = 5},
		O.PERFECT_DODGE, O.PERFECT_DODGE, O.PERFECT_DODGE, O.PERFECT_DODGE],
	"parry after the i-frames": [{dodge = D.GROUND, dodge_frame = 10, guard_frame = 5},
		O.PERFECT_PARRY, O.PERFECT_PARRY, O.HIT, O.PERFECT_PARRY],
}

var config: DefenseConfig = preload("res://data/combat/defense_config.tres")


func _request(attack_class: A = A.NORMAL, reaction: R = R.STUMBLE) -> HitRequest:
	var request := HitRequest.new()
	request.hit = HitData.new()
	request.hit.power = POWER
	request.hit.stagger = STAGGER
	request.hit.hitstop_frames = HITSTOP
	request.hit.attack_class = attack_class
	request.hit.reaction = reaction
	return request


func _state(fields: Dictionary) -> DefenceState:
	var state := DefenceState.new()
	for field: String in fields:
		state.set(field, fields[field])
	return state


func _resolve(fields: Dictionary, attack_class: A = A.NORMAL) -> HitResult:
	return HitResolver.resolve(_request(attack_class), _state(fields), config)


func _values(result: HitResult) -> Dictionary:
	return {
		damage = result.damage, stagger = result.stagger, reaction = result.reaction,
		reaction_frames = result.reaction_frames, hitstop = result.hitstop_frames, ichor = result.ichor,
		resolve = result.resolve_damage, slow = result.attacker_slow, slow_frames = result.attacker_slow_frames,
	}


## All fields for an outcome of the standard hit; whatever is not named must keep its neutral value.
func _expected(changes: Dictionary) -> Dictionary:
	var values: Dictionary = _values(HitResult.new())
	values.merge(changes, true)
	return values


func test_every_state_against_every_class() -> void:
	for state: String in TABLE:
		for i: int in CLASSES.size():
			var result: HitResult = _resolve(TABLE[state][0], CLASSES[i])
			assert_eq(result.outcome, TABLE[state][i + 1], "%s against %s" % [state, A.keys()[CLASSES[i]]])


func test_all_fields_of_every_outcome() -> void:
	var parry: Dictionary = {ichor = 15.0, resolve = 40.0, hitstop = 8.0}
	var guard_break: Dictionary = {damage = 30.0, hitstop = 6.0, reaction = R.GUARD_BREAK, reaction_frames = 40.0}
	var cases: Array[Array] = [
		["ignored", {is_immune = true}, A.NORMAL, {}],
		["dodged", {dodge = D.GROUND, dodge_frame = 8}, A.NORMAL, {}],
		["perfect dodge", {dodge = D.GROUND, dodge_frame = 2}, A.UNPARRYABLE,
			{ichor = 10.0, slow = 0.3, slow_frames = 24.0}],
		["perfect air dodge", {dodge = D.AIR, dodge_frame = 2}, A.NORMAL,
			{ichor = 10.0, slow = 0.3, slow_frames = 24.0}],
		["parry normal", {guard_frame = 3}, A.NORMAL, parry],
		["parry crushing", {guard_frame = 3}, A.CRUSHING, parry],
		["parry clash", {guard_frame = 3}, A.CLASH, {ichor = 15.0, resolve = 80.0, hitstop = 8.0}],
		["guarded", {guard_frame = 9}, A.NORMAL, {damage = 30.0, hitstop = 6.0}],
		["guard broken by crushing", {guard_frame = 9}, A.CRUSHING, guard_break],
		["guard broken by clash", {guard_frame = 9, armour = R.LAUNCH}, A.CLASH, guard_break],
		["hit", {}, A.NORMAL,
			{damage = 100.0, stagger = 20.0, hitstop = 6.0, reaction = R.STUMBLE, reaction_frames = 24.0}],
		["unparryable through guard", {guard_frame = 30}, A.UNPARRYABLE,
			{damage = 100.0, stagger = 20.0, hitstop = 6.0, reaction = R.STUMBLE, reaction_frames = 24.0}],
		["armoured", {armour = R.STUMBLE}, A.NORMAL, {damage = 100.0, stagger = 20.0, hitstop = 6.0}],
	]
	for case: Array in cases:
		assert_eq(_values(_resolve(case[1], case[2])), _expected(case[3]), case[0])


## Outcome for each frame from `first` on.
func _outcomes(fields: Dictionary, frame_field: String, first: int, last: int) -> Array[O]:
	var result: Array[O] = []
	for frame: int in range(first, last + 1):
		var with_frame: Dictionary = fields.duplicate()
		with_frame[frame_field] = frame
		result.append(_resolve(with_frame).outcome)
	return result


func _row(parts: Array[Array]) -> Array[O]:
	var result: Array[O] = []
	for part: Array in parts:
		for i: int in part[1]:
			result.append(part[0])
	return result


func test_ground_dodge_frame_by_frame() -> void:
	assert_eq(_outcomes({dodge = D.GROUND}, "dodge_frame", 0, 20),
			_row([[O.HIT, 2], [O.PERFECT_DODGE, 6], [O.DODGED, 2], [O.HIT, 11]]))


func test_air_dodge_frame_by_frame() -> void:
	assert_eq(_outcomes({dodge = D.AIR}, "dodge_frame", 0, 18),
			_row([[O.HIT, 2], [O.PERFECT_DODGE, 5], [O.DODGED, 1], [O.HIT, 11]]))


func test_parry_frame_by_frame() -> void:
	assert_eq(_outcomes({}, "guard_frame", 0, 12), _row([[O.HIT, 3], [O.PERFECT_PARRY, 6], [O.GUARDED, 4]]))


func test_narrowed_parry_frame_by_frame() -> void:
	assert_eq(_outcomes({is_parry_narrowed = true}, "guard_frame", 0, 12),
			_row([[O.HIT, 3], [O.PERFECT_PARRY, 3], [O.GUARDED, 7]]))


func test_armour_against_every_reaction() -> void:
	var frames: Dictionary[R, float] = {
		R.NONE: 0.0, R.FLINCH: 14.0, R.STUMBLE: 24.0, R.KNOCKDOWN: 40.0, R.LAUNCH: 40.0}
	for reaction: R in frames:
		for armour: R in frames:
			var result: HitResult = HitResolver.resolve(
					_request(A.NORMAL, reaction), _state({armour = armour}), config)
			var passes: bool = reaction > armour
			var label: String = "%s against armour %s" % [R.keys()[reaction], R.keys()[armour]]
			assert_eq(result.reaction, reaction if passes else R.NONE, label)
			assert_eq(result.reaction_frames, frames[reaction] if passes else 0.0, label)
			assert_eq(result.damage, POWER, label)


func test_later_hits_stop_for_one_frame_but_a_parry_keeps_its_own() -> void:
	var expected: Dictionary[int, float] = {0: 1.0, 5: 8.0, 9: 1.0}
	for guard_frame: int in expected:
		var request: HitRequest = _request()
		request.is_later_hit = true
		var result: HitResult = HitResolver.resolve(request, _state({guard_frame = guard_frame}), config)
		assert_eq(result.hitstop_frames, expected[guard_frame], "guard frame %d" % guard_frame)


func test_riposte_raises_stagger_only() -> void:
	var request: HitRequest = _request()
	request.stagger_mult = config.riposte_stagger_mult
	var result: HitResult = HitResolver.resolve(request, DefenceState.new(), config)
	assert_eq(result.stagger, 30.0)
	assert_eq(result.damage, POWER)


func test_inputs_stay_untouched_and_results_are_separate() -> void:
	var request: HitRequest = _request()
	var state: DefenceState = _state({guard_frame = 9, resist = 0.1})
	var first: HitResult = HitResolver.resolve(request, state, config)
	var second: HitResult = HitResolver.resolve(request, state, config)
	assert_ne(first, second)
	assert_eq(_values(first), _values(second))
	assert_eq([request.hit.power, request.bonus_sum, state.guard_frame, state.resist], [POWER, 0.0, 9, 0.1])
