class_name FairnessRules extends RefCounted
## Combat Design 7.5, rules 1 and 2, for actions of enemies. Startup is the telegraph (Technical Architecture 7).
## Rule 3 is in SequenceRules. The 36 frames of off-screen attacks cannot be checked: no field says that an attack may
## start off-screen, and at the moment none does (Phase 3 plan, I-30).

const MIN_TELEGRAPH_FRAMES: int = 24
const MIN_TELEGRAPH_UNPARRYABLE_FRAMES: int = 36
const MAX_HIT_POWER: float = 350.0


static func check(action: ActionData) -> Array[String]:
	var findings: Array[String] = []
	var needed: int = MIN_TELEGRAPH_FRAMES
	for i: int in action.hits.size():
		var hit: HitData = action.hits[i]
		if hit == null:
			continue
		if hit.attack_class == HitData.AttackClass.UNPARRYABLE:
			needed = MIN_TELEGRAPH_UNPARRYABLE_FRAMES
		if hit.power > MAX_HIT_POWER:
			findings.append("hit %d: power %s is above %s" % [i, hit.power, MAX_HIT_POWER])
	if action.startup_frames < needed:
		findings.append("telegraphs for %d frames, needs %d" % [action.startup_frames, needed])
	return findings
