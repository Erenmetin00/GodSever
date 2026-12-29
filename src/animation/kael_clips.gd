class_name KaelClips extends RefCounted
## Which clip belongs to what Kael does. Names follow Asset Pipeline 3. Pure lookups, no nodes.

const IDLE := &"kael_loco_idle"
const RUN := &"kael_loco_run"
const SPRINT := &"kael_loco_sprint"
const RISE := &"kael_air_rise"
const FALL := &"kael_air_fall"
const LAND := &"kael_air_land"
const DASH := &"kael_dash_ground"
const AIR_DASH := &"kael_dash_air"
const TECH_ROLL := &"kael_react_tech_roll"
const GUARD := &"kael_def_guard"
const PARRY := &"kael_def_parry"
const CHARGE := &"kael_gs_charge_hold"
const SEVER := &"kael_sever"
const STUMBLE_FRONT := &"kael_react_stumble_front"
const STUMBLE_BACK := &"kael_react_stumble_back"
const GUARD_BREAK := &"kael_react_guard_break"
const KNOCKDOWN := &"kael_react_knockdown"
const GET_UP := &"kael_react_get_up"
const DEATH := &"kael_react_death"
const FLINCH_FRONT := &"kael_react_flinch_front"
const FLINCH_BACK := &"kael_react_flinch_back"
const FLINCH_LEFT := &"kael_react_flinch_left"
const FLINCH_RIGHT := &"kael_react_flinch_right"

## States that look the same for as long as they last. The ids are those of the player's state machine.
const HELD: Dictionary[StringName, StringName] = {
	&"guard": GUARD,
	&"charge": CHARGE,
	&"sever": SEVER,
	&"dead": DEATH,
}


## Additive clip for a hit. `from` points to the attacker in Kael's space, -Z is forward.
static func flinch(from: Vector3) -> StringName:
	if absf(from.x) > absf(from.z):
		return FLINCH_RIGHT if from.x > 0.0 else FLINCH_LEFT
	return FLINCH_BACK if from.z > 0.0 else FLINCH_FRONT


## Full-body clip of a reaction, empty if an additive flinch is enough.
static func reaction(kind: HitData.Reaction, from: Vector3) -> StringName:
	match kind:
		HitData.Reaction.STUMBLE:
			return STUMBLE_BACK if from.z > 0.0 else STUMBLE_FRONT
		HitData.Reaction.KNOCKDOWN, HitData.Reaction.LAUNCH:
			return KNOCKDOWN
		HitData.Reaction.GUARD_BREAK:
			return GUARD_BREAK
	return &""
