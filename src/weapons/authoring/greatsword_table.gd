class_name GreatswordTable extends RefCounted
## Authoring source of the Greatsword numbers. Builds an ActionData per slot, together with GreatswordPoses.
## Not used by the game: the .tres files are the truth, see bake_greatsword.gd.

const FEEDBACK := "res://data/combat/feedback/feedback_%s.tres"
const LENGTH_M: float = 2.4
const RADIUS_M: float = 0.14
const HANDLE_M: float = 0.2
## The landing of the plunge is a shock around Kael, wider than the blade. A path has one radius for all its hits.
const PLUNGE_RADIUS_M: float = 1.5

const FREE := ActionData.Commitment.FREE
const FIRM := ActionData.Commitment.FIRM
const COMMIT := ActionData.Commitment.COMMIT
const FINISHER := ActionData.FINISHER
const FLINCH := HitData.Reaction.FLINCH
const STUMBLE := HitData.Reaction.STUMBLE
const KNOCKDOWN := HitData.Reaction.KNOCKDOWN
const LAUNCH := HitData.Reaction.LAUNCH

## Weapon Bible 2: S, A, R, C, Pow, Stg, Tag. Then reaction, hitstop, knockback in metres, feedback.
const ATTACKS: Dictionary[StringName, Array] = {
	&"l1": [12, 4, 22, 22, 44, 8, FREE, FLINCH, 3, 0.5, "light"],
	&"l2": [11, 4, 22, 21, 46, 8, FREE, FLINCH, 3, 0.5, "light"],
	&"l3": [13, 5, 24, 24, 54, 10, FREE, FLINCH, 3, 0.7, "light"],
	&"l4": [18, 6, 32, FINISHER, 106, 24, FIRM, KNOCKDOWN, 6, 1.6, "finisher"],
	&"pl": [16, 10, 28, 32, 84, 18, FIRM, STUMBLE, 3, 1.2, "heavy"],
	&"h": [20, 5, 28, 32, 82, 20, FIRM, STUMBLE, 6, 1.4, "heavy"],
	&"hc": [38, 5, 34, FINISHER, 150, 36, COMMIT, KNOCKDOWN, 6, 2.2, "finisher"],
	&"th": [18, 6, 28, 32, 74, 20, FIRM, STUMBLE, 6, 1.2, "heavy"],
	&"bh": [15, 5, 28, 26, 58, 14, FIRM, LAUNCH, 7, 0.3, "launcher"],
	&"dl": [9, 5, 24, 22, 48, 10, FREE, FLINCH, 3, 0.6, "light"],
	&"al1": [9, 4, 18, 18, 34, 6, FREE, FLINCH, 3, 0.2, "aerial"],
	&"al2": [9, 4, 18, 18, 36, 6, FREE, FLINCH, 3, 0.2, "aerial"],
	&"al3": [12, 5, 24, FINISHER, 60, 12, FIRM, KNOCKDOWN, 6, 0.5, "finisher"],
	&"ah": [14, 8, 30, FINISHER, 92, 26, COMMIT, KNOCKDOWN, 6, 1.0, "finisher"],
	&"wa": [6, 20, 24, 34, 70, 26, COMMIT, STUMBLE, 6, 1.6, "heavy"],
	&"sw": [14, 5, 26, 28, 66, 20, FIRM, STUMBLE, 6, 1.2, "heavy"],
}
## Hardly any step while the blade is lifted, most of it just before and during the hit, planted afterwards.
const MOTION: Dictionary[StringName, Array] = {
	&"l1": [Vector2(0, 0), Vector2(9, 0.1), Vector2(15, 0.95), Vector2(18, 1.0)],
	&"l2": [Vector2(0, 0), Vector2(8, 0.08), Vector2(14, 0.85), Vector2(17, 0.9)],
	&"l3": [Vector2(0, 0), Vector2(10, 0.12), Vector2(17, 1.1), Vector2(20, 1.2)],
	&"l4": [Vector2(0, 0), Vector2(14, 0.15), Vector2(21, 1.45), Vector2(24, 1.6)],
	&"pl": [Vector2(0, 0), Vector2(12, 0.1), Vector2(21, 0.9), Vector2(26, 1.0)],
	&"h": [Vector2(0, 0), Vector2(16, 0.1), Vector2(23, 1.25), Vector2(26, 1.4)],
	# The first 20 frames are the hold of the charge.
	&"hc": [Vector2(0, 0), Vector2(20, 0), Vector2(34, 0.1), Vector2(41, 1.45), Vector2(44, 1.6)],
	# The whole attack is a run; only the first frames gather it.
	&"th": [Vector2(0, 0), Vector2(3, 0.1), Vector2(20, 4.6), Vector2(24, 5.0)],
	&"bh": [Vector2(0, 0), Vector2(11, 0.1), Vector2(17, 0.8), Vector2(20, 0.9)],
	# Carries the speed of the dash on.
	&"dl": [Vector2(0, 0), Vector2(6, 0.6), Vector2(12, 1.45), Vector2(16, 1.6)],
	&"al1": [Vector2(0, 0), Vector2(6, 0.05), Vector2(12, 0.45), Vector2(14, 0.5)],
	&"al2": [Vector2(0, 0), Vector2(6, 0.05), Vector2(12, 0.45), Vector2(14, 0.5)],
	&"al3": [Vector2(0, 0), Vector2(9, 0.05), Vector2(15, 0.4), Vector2(17, 0.4)],
	# Over before the fall repeats a frame, otherwise its length would decide how far he flies.
	&"ah": [Vector2(0, 0), Vector2(8, 0.02), Vector2(16, 0.5)],
	&"wa": [Vector2(0, 0), Vector2(17, 0.05), Vector2(24, 0.85), Vector2(27, 0.95)],
	&"sw": [Vector2(0, 0), Vector2(10, 0.1), Vector2(17, 1.05), Vector2(20, 1.2)],
}
const STRING: Dictionary[StringName, StringName] = {
	&"l1": &"l2", &"l2": &"l3", &"l3": &"l4", &"al1": &"al2", &"al2": &"al3",
}
const LAUNCH_HEIGHT_M: float = 3.2
const AIR_HOLD_FRAMES: int = 10
## Combat Design 6, by hitstop: light, heavy, launcher.
const JUGGLE_WEIGHT: Dictionary[int, float] = {3: 8.0, 6: 18.0, 7: 25.0}
## Weapon Bible 2: "armour against flinch from L3". The pause branch is the third light of its string.
const ARMOURED: Array[StringName] = [&"l3", &"l4", &"pl"]
## Plunge: the blade meets whoever is below, the landing is the strong part. Last frame, power and stagger of the first.
const FALL_LAST_FRAME: int = 19
const FALL_POWER: float = 28.0
const FALL_STAGGER: float = 8.0
## Weapon art: absorbs in 1-20, strikes from here on.
const ART_FIRST_HIT: int = 22
const ART_LAST_ABSORB: int = 20


static func action(slot: StringName) -> ActionData:
	var row: Array = ATTACKS[slot]
	var result := ActionData.new()
	result.id = StringName("gs_" + slot)
	result.animation = StringName("kael_gs_" + slot)
	result.startup_frames = row[0]
	result.active_frames = row[1]
	result.recovery_frames = row[2]
	result.cancel_frame = row[3]
	result.commitment = row[6]
	result.motion_keys = PackedVector2Array(MOTION[slot])
	result.hits = [_hit(slot, result)]
	var radius: float = PLUNGE_RADIUS_M if slot == &"ah" else RADIUS_M
	result.path = PathCurve.bake(GreatswordPoses.of(slot), result, LENGTH_M, radius, HANDLE_M)
	if STRING.has(slot):
		result.followups = {InputActions.LIGHT: StringName("gs_" + STRING[slot])}
	result.is_air = slot.begins_with("al")
	result.air_hold_frames = AIR_HOLD_FRAMES if result.is_air else 0
	if slot in ARMOURED:
		result.armour = FLINCH
		result.armour_first_frame = 1
		result.armour_last_frame = result.last_active_frame()
	_add_special(slot, result)
	return result


## Rules only one action has.
static func _add_special(slot: StringName, result: ActionData) -> void:
	match slot:
		&"l2":
			result.pause_followup = &"gs_pl"
			result.pause_first_frame = 14
			result.pause_last_frame = 30
		&"hc":
			result.charge_levels = PackedVector2Array([Vector2(20, 1.0), Vector2(45, 1.6)])
			result.charge_skip_frames = 20
		&"ah":
			result.is_air = true
			result.is_plunge = true
			result.air_hold_frames = result.startup_frames
			_split_plunge(result)
		&"wa":
			result.priority = 25
			result.absorb_first_frame = 1
			result.absorb_last_frame = ART_LAST_ABSORB
			result.absorb_damage_share = 0.5
			result.hits[0].first_frame = ART_FIRST_HIT


static func _split_plunge(result: ActionData) -> void:
	var landing: HitData = result.hits[0]
	var fall: HitData = landing.duplicate()
	fall.last_frame = FALL_LAST_FRAME
	fall.power = FALL_POWER
	fall.stagger = FALL_STAGGER
	fall.reaction = STUMBLE
	fall.knockback_m = 0.0
	fall.feedback = load(FEEDBACK % "heavy")
	landing.group = 1
	landing.first_frame = FALL_LAST_FRAME + 1
	landing.power -= FALL_POWER
	landing.stagger -= FALL_STAGGER
	result.hits = [fall, landing]


static func _hit(slot: StringName, result: ActionData) -> HitData:
	var row: Array = ATTACKS[slot]
	var hit := HitData.new()
	hit.first_frame = result.startup_frames + 1
	hit.last_frame = result.last_active_frame()
	hit.power = row[4]
	hit.stagger = row[5]
	hit.reaction = row[7]
	hit.hitstop_frames = row[8]
	hit.juggle_weight = JUGGLE_WEIGHT[hit.hitstop_frames]
	hit.knockback_m = row[9]
	hit.feedback = load(FEEDBACK % row[10])
	match slot:
		&"bh":
			hit.flags = HitData.FLAG_LAUNCH
			hit.launch_height_m = LAUNCH_HEIGHT_M
		&"al3", &"ah":
			hit.flags = HitData.FLAG_SLAM
		&"hc":
			hit.flags = HitData.FLAG_GUARD_CRUSH
	return hit
