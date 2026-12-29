class_name SequenceRules extends RefCounted
## Combat Design 7.5, rule 3: no sequence above 700 damage without a gap in which Kael can act. For enemies.
##
## Judged for a Kael who is hit by everything, with the shortest pause the data allow. The immunity after two hits
## (rule 4) is left out on purpose: it would hide a sequence that is only bearable because of it. Not visible in
## actions, and therefore not checked: two enemies at once, and attacks an enemy chooses one after the other.

const MAX_SEQUENCE_POWER: float = 700.0
## Ends loops without damage.
const MAX_ACTIONS: int = 24


## One hit group: it strikes once, somewhere in its windows.
class Strike:
	var first: int = 0
	var last: int = 0
	var power: float = 0.0
	## Frames in which Kael cannot act.
	var stun: float = 0.0


## `by_id` holds the actions `start` may continue with. Reports the first sequence found.
static func check(start: ActionData, by_id: Dictionary[StringName, ActionData],
		config: DefenseConfig) -> Array[String]:
	for i: int in strikes(start, config).size():
		var finding: String = _follow([start], i, 0, 0.0, INF, by_id, config)
		if finding != "":
			return [finding]
	return []


static func strikes(action: ActionData, config: DefenseConfig) -> Array[Strike]:
	var groups: Dictionary[int, Strike] = {}
	for hit: HitData in action.hits:
		if hit == null:
			continue
		if not groups.has(hit.group):
			groups[hit.group] = Strike.new()
			groups[hit.group].first = hit.first_frame
		var strike: Strike = groups[hit.group]
		strike.first = mini(strike.first, hit.first_frame)
		strike.last = maxi(strike.last, hit.last_frame)
		strike.power = maxf(strike.power, hit.power)
		strike.stun = maxf(strike.stun, stun_of(hit, config))
	var result: Array[Strike] = groups.values()
	result.sort_custom(func(a: Strike, b: Strike) -> bool: return a.first < b.first)
	return result


## Without the tech roll, and with a broken guard where the attack breaks it.
static func stun_of(hit: HitData, config: DefenseConfig) -> float:
	var stun: float = 0.0
	match hit.reaction:
		HitData.Reaction.FLINCH:
			stun = config.flinch_frames
		HitData.Reaction.STUMBLE:
			stun = config.stumble_frames
		HitData.Reaction.KNOCKDOWN, HitData.Reaction.LAUNCH, HitData.Reaction.GUARD_BREAK:
			stun = config.knockdown_frames
	if hit.attack_class in [HitData.AttackClass.CRUSHING, HitData.AttackClass.CLASH]:
		stun = maxf(stun, config.guard_break_frames)
	return stun


## Adds up the last action of `chain` and goes on with its followups. `begin` is the time before its frame 1,
## `dodgeable_from` the first frame on which a dash after the last hit would already protect.
static func _follow(chain: Array[ActionData], from_strike: int, begin: int, power: float, dodgeable_from: float,
		by_id: Dictionary[StringName, ActionData], config: DefenseConfig) -> String:
	var action: ActionData = chain[-1]
	for strike: Strike in strikes(action, config).slice(from_strike):
		var is_first: bool = dodgeable_from == INF
		if not is_first and begin + strike.first >= dodgeable_from:
			return ""
		power += strike.power
		var free: float = begin + strike.last + strike.stun + config.ground_iframes.x
		dodgeable_from = free if is_first else maxf(dodgeable_from, free)
		if power > MAX_SEQUENCE_POWER:
			var names: Array = chain.map(func(a: ActionData) -> String: return a.id)
			return "%s reaches %s damage without a gap, the limit is %s" % [
				" > ".join(names), power, MAX_SEQUENCE_POWER]
	if chain.size() >= MAX_ACTIONS:
		return ""
	# The next action plays its first frame on the Cancel frame.
	begin += action.total_frames() if action.is_finisher() else action.cancel_frame - 1
	for id: StringName in action.followups.values() + [action.pause_followup]:
		if by_id.has(id):
			var longer: Array[ActionData] = chain + ([by_id[id]] as Array[ActionData])
			var finding: String = _follow(longer, 0, begin, power, dodgeable_from, by_id, config)
			if finding != "":
				return finding
	return ""
