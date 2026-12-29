class_name ReferenceResolver extends RefCounted
## Small resolver written from the design, to prove the tests. The game never uses it.


static func resolve(request: HitRequest, defence: DefenceState, config: DefenseConfig) -> HitResult:
	var result := HitResult.new()
	if defence.is_dead or defence.is_immune:
		return result
	var is_air: bool = defence.dodge == DefenceState.Dodge.AIR
	if defence.dodge != DefenceState.Dodge.NONE:
		if _inside(defence.dodge_frame, config.air_perfect if is_air else config.ground_perfect):
			return _perfect_dodge(result, config)
		if _inside(defence.dodge_frame, config.air_iframes if is_air else config.ground_iframes):
			result.outcome = HitResult.Outcome.DODGED
			return result
	var hit: HitData = request.hit
	var full: float = _damage(request, defence, config)
	if defence.guard_frame > 0 and hit.attack_class != HitData.AttackClass.UNPARRYABLE:
		if _inside(defence.guard_frame, config.parry_window_narrowed if defence.is_parry_narrowed else config.parry_window):
			return _parry(result, hit, config)
		if defence.guard_frame > config.parry_window.y:
			return _guard(result, hit, full * config.guard_damage_share, config)
	result.outcome = HitResult.Outcome.HIT
	result.damage = full
	result.stagger = hit.stagger * request.stagger_mult
	result.hitstop_frames = config.later_hit_hitstop_frames if request.is_later_hit else float(hit.hitstop_frames)
	if hit.reaction > defence.armour:
		result.reaction = hit.reaction
		result.reaction_frames = {
			HitData.Reaction.FLINCH: config.flinch_frames, HitData.Reaction.STUMBLE: config.stumble_frames,
		}.get(hit.reaction, config.knockdown_frames)
	return result


static func _inside(frame: int, window: Vector2i) -> bool:
	return frame >= window.x and frame <= window.y


static func _damage(request: HitRequest, defence: DefenceState, config: DefenseConfig) -> float:
	return (request.hit.power * request.weapon_level_mult * request.charge_mult
		* (1.0 + minf(request.bonus_sum, config.bonus_cap))
		* (config.broken_mult if defence.is_broken else 1.0) * (1.0 - defence.resist))


static func _perfect_dodge(result: HitResult, config: DefenseConfig) -> HitResult:
	result.outcome = HitResult.Outcome.PERFECT_DODGE
	result.ichor = config.perfect_dodge_ichor
	result.attacker_slow = config.perfect_dodge_slow
	result.attacker_slow_frames = config.perfect_dodge_slow_frames
	return result


static func _parry(result: HitResult, hit: HitData, config: DefenseConfig) -> HitResult:
	var is_clash: bool = hit.attack_class == HitData.AttackClass.CLASH
	result.outcome = HitResult.Outcome.PERFECT_PARRY
	result.ichor = config.parry_ichor
	result.resolve_damage = config.parry_resolve_damage_clash if is_clash else config.parry_resolve_damage
	result.hitstop_frames = config.parry_hitstop_frames
	return result


static func _guard(result: HitResult, hit: HitData, damage: float, config: DefenseConfig) -> HitResult:
	result.damage = damage
	result.hitstop_frames = hit.hitstop_frames
	result.outcome = HitResult.Outcome.GUARDED
	if hit.attack_class != HitData.AttackClass.NORMAL:
		result.outcome = HitResult.Outcome.GUARD_BROKEN
		result.reaction = HitData.Reaction.GUARD_BREAK
		result.reaction_frames = config.guard_break_frames
	return result
