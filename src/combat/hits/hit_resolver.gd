class_name HitResolver extends RefCounted
## Pure: no nodes, no randomness, no side effects (Technical Architecture 6.6).
## The order of the checks is the rule: whatever answers the hit first decides the outcome.


static func resolve(request: HitRequest, defence: DefenceState, config: DefenseConfig) -> HitResult:
	if defence.is_dead or defence.is_immune:
		return HitResult.new()
	if _is_dodged(defence, config):
		return _dodge(defence, config)
	var attack_class: HitData.AttackClass = request.hit.attack_class
	# Neither parry nor guard answers these, so a held guard changes nothing (Combat Design 7.4).
	if attack_class != HitData.AttackClass.UNPARRYABLE:
		var window: Vector2i = parry_window(defence.is_parry_narrowed, config)
		if _is_within(defence.guard_frame, window):
			return _parry(attack_class, config)
		if defence.guard_frame > window.y:
			return _guard(request, defence, config)
	if defence.is_shielded:
		return _shielded(request, defence, config)
	return _hit(request, defence, config)


static func parry_window(is_narrowed: bool, config: DefenseConfig) -> Vector2i:
	return config.parry_window_narrowed if is_narrowed else config.parry_window


## A launched target lies as long as a knocked down one once it has landed.
static func reaction_frames(reaction: HitData.Reaction, config: DefenseConfig) -> float:
	match reaction:
		HitData.Reaction.FLINCH:
			return config.flinch_frames
		HitData.Reaction.STUMBLE:
			return config.stumble_frames
		HitData.Reaction.KNOCKDOWN, HitData.Reaction.LAUNCH:
			return config.knockdown_frames
		HitData.Reaction.GUARD_BREAK:
			return config.guard_break_frames
	return 0.0


static func _is_within(frame: int, window: Vector2i) -> bool:
	return frame >= window.x and frame <= window.y


static func _is_dodged(defence: DefenceState, config: DefenseConfig) -> bool:
	match defence.dodge:
		DefenceState.Dodge.GROUND:
			return _is_within(defence.dodge_frame, config.ground_iframes)
		DefenceState.Dodge.AIR:
			return _is_within(defence.dodge_frame, config.air_iframes)
	return false


static func _dodge(defence: DefenceState, config: DefenseConfig) -> HitResult:
	var result := HitResult.new()
	var is_air: bool = defence.dodge == DefenceState.Dodge.AIR
	if not _is_within(defence.dodge_frame, config.air_perfect if is_air else config.ground_perfect):
		result.outcome = HitResult.Outcome.DODGED
		return result
	result.outcome = HitResult.Outcome.PERFECT_DODGE
	result.ichor = config.perfect_dodge_ichor
	result.attacker_slow = config.perfect_dodge_slow
	result.attacker_slow_frames = config.perfect_dodge_slow_frames
	return result


static func _parry(attack_class: HitData.AttackClass, config: DefenseConfig) -> HitResult:
	var is_clash: bool = attack_class == HitData.AttackClass.CLASH
	var result := HitResult.new()
	result.outcome = HitResult.Outcome.PERFECT_PARRY
	result.ichor = config.parry_ichor
	result.resolve_damage = config.parry_resolve_damage_clash if is_clash else config.parry_resolve_damage
	result.hitstop_frames = config.parry_hitstop_frames
	return result


## Guard-breaking attacks still pass only the guard share; the stun is the price (plan, I-06).
static func _guard(request: HitRequest, defence: DefenceState, config: DefenseConfig) -> HitResult:
	var result := HitResult.new()
	result.outcome = HitResult.Outcome.GUARDED
	result.damage = DamageFormula.damage(request, defence, config) * config.guard_damage_share
	result.hitstop_frames = _hitstop(request, config)
	if request.hit.attack_class != HitData.AttackClass.NORMAL:
		result.outcome = HitResult.Outcome.GUARD_BROKEN
		result.reaction = HitData.Reaction.GUARD_BREAK
		result.reaction_frames = reaction_frames(result.reaction, config)
	return result


## A shield loses value instead of breaking at once; its owner decides what happens at 0 (Combat Design 8).
static func _shielded(request: HitRequest, defence: DefenceState, config: DefenseConfig) -> HitResult:
	var result := HitResult.new()
	result.outcome = HitResult.Outcome.GUARDED
	result.damage = DamageFormula.damage(request, defence, config) * config.guard_damage_share
	result.hitstop_frames = _hitstop(request, config)
	var is_crushing: bool = request.hit.flags & HitData.FLAG_GUARD_CRUSH != 0
	result.guard_damage = request.hit.stagger * request.stagger_mult * (config.guard_crush_mult if is_crushing else 1.0)
	return result


static func _hit(request: HitRequest, defence: DefenceState, config: DefenseConfig) -> HitResult:
	var result := HitResult.new()
	result.outcome = HitResult.Outcome.HIT
	result.damage = DamageFormula.damage(request, defence, config)
	result.stagger = request.hit.stagger * request.stagger_mult
	result.hitstop_frames = _hitstop(request, config)
	if defence.absorb_share < 1.0:
		result.damage *= defence.absorb_share
		result.was_absorbed = true
		return result
	# Armour stops the reaction, never the damage.
	if request.hit.reaction > defence.armour:
		result.reaction = request.hit.reaction
		result.reaction_frames = reaction_frames(result.reaction, config)
	return result


static func _hitstop(request: HitRequest, config: DefenseConfig) -> float:
	return config.later_hit_hitstop_frames if request.is_later_hit else float(request.hit.hitstop_frames)
