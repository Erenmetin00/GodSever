class_name DamageTable extends RefCounted
## Combat Design 6.1 with hand-calculated results, plus the values around damage that belong to the attack side.
## damage = Power x WeaponLevel x ChargeMult x (1 + min(bonus, 0.60)) x TargetState x (1 - Resist)

## power, level, charge, bonus, broken, resist, expected
const ROWS: Array[Array] = [
	[44.0, 1.0, 1.0, 0.0, false, 0.0, 44.0],
	[100.0, 1.12, 1.0, 0.0, false, 0.0, 112.0],
	[100.0, 1.5, 1.0, 0.0, false, 0.0, 150.0],
	[150.0, 1.0, 1.6, 0.0, false, 0.0, 240.0],
	[100.0, 1.0, 1.0, 0.2, false, 0.0, 120.0],
	[100.0, 1.0, 1.0, 0.59, false, 0.0, 159.0],
	[100.0, 1.0, 1.0, 0.6, false, 0.0, 160.0],
	[100.0, 1.0, 1.0, 0.61, false, 0.0, 160.0],
	[100.0, 1.0, 1.0, 3.0, false, 0.0, 160.0],
	[100.0, 1.0, 1.0, 0.0, true, 0.0, 125.0],
	[100.0, 1.0, 1.0, 0.0, false, 0.3, 70.0],
	# The cap covers the bonuses only: level, charge and the Broken state come on top.
	[100.0, 1.5, 1.6, 0.0, false, 0.0, 240.0],
	[100.0, 1.0, 1.0, 0.6, true, 0.0, 200.0],
	[100.0, 1.25, 1.6, 0.9, true, 0.1, 360.0],
]


static func check(resolve: Callable, config: DefenseConfig) -> Array[String]:
	var findings: Array[String] = []
	for row: Array in ROWS:
		var result: HitResult = resolve.call(_request(row), _target(row), config)
		if not is_equal_approx(result.damage, row[6] as float):
			findings.append("%s: damage %s" % [row, result.damage])
	# Pass-through of a guard is a share of the finished damage: 200 x 0.3.
	var guarding: DefenceState = _target([0, 0, 0, 0, false, 0.0])
	guarding.guard_frame = 9
	var guarded: HitResult = resolve.call(_request([100.0, 1.25, 1.0, 0.6]), guarding, config)
	if not is_equal_approx(guarded.damage, 60.0):
		findings.append("guarded with bonuses: damage %s, expected 60" % guarded.damage)
	findings.append_array(_check_attack_side(resolve, config))
	return findings


## Riposte raises stagger but not damage; later hits of an action freeze for 1f only.
static func _check_attack_side(resolve: Callable, config: DefenseConfig) -> Array[String]:
	var request: HitRequest = DefenceMatrix.request(HitData.AttackClass.NORMAL)
	request.stagger_mult = 1.5
	var riposte: HitResult = resolve.call(request, DefenceState.new(), config)
	var findings: Array[String] = DefenceMatrix.compare("riposte", riposte, {damage = 100.0, stagger = 15.0})
	request = DefenceMatrix.request(HitData.AttackClass.NORMAL)
	request.is_later_hit = true
	var later: HitResult = resolve.call(request, DefenceState.new(), config)
	findings.append_array(DefenceMatrix.compare("later hit", later, {damage = 100.0, hitstop_frames = 1.0}))
	for pair: Array in [["FLINCH", 14.0], ["STUMBLE", 24.0], ["KNOCKDOWN", 40.0]]:
		request = DefenceMatrix.request(HitData.AttackClass.NORMAL)
		request.hit.reaction = HitData.Reaction[pair[0]]
		var hit: HitResult = resolve.call(request, DefenceState.new(), config)
		findings.append_array(DefenceMatrix.compare(pair[0] as String, hit,
			{reaction = HitData.Reaction[pair[0]], reaction_frames = pair[1]}))
	return findings


static func _request(row: Array) -> HitRequest:
	var request: HitRequest = DefenceMatrix.request(HitData.AttackClass.NORMAL)
	request.hit.power = row[0]
	request.weapon_level_mult = row[1]
	request.charge_mult = row[2]
	request.bonus_sum = row[3]
	return request


static func _target(row: Array) -> DefenceState:
	var state := DefenceState.new()
	state.is_broken = row[4]
	state.resist = row[5]
	return state
