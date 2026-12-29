class_name DamageFormula extends RefCounted
## Combat Design 6.1. Pure; the share that passes through a guard is applied by HitResolver.


static func damage(request: HitRequest, defence: DefenceState, config: DefenseConfig) -> float:
	var bonus: float = 1.0 + minf(request.bonus_sum, config.bonus_cap)
	var target_state: float = config.broken_mult if defence.is_broken else 1.0
	return (request.hit.power * request.weapon_level_mult * request.charge_mult * bonus
			* target_state * (1.0 - defence.resist))
