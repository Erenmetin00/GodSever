extends SceneTree
## Writes data/weapons/greatsword/*.tres from the tables here and in GreatswordPoses:
##   godot --headless --path . -s src/weapons/authoring/bake_greatsword.gd
## The .tres files are the truth: this overwrites values that were tuned in them by hand.

const FOLDER := "res://data/weapons/greatsword/"
const FEEDBACK := "res://data/combat/feedback/feedback_%s.tres"
const VISUAL := "res://scenes/weapons/greatsword.tscn"
const LENGTH_M: float = 2.4
const RADIUS_M: float = 0.14
const HANDLE_M: float = 0.2

const FREE := ActionData.Commitment.FREE
const FIRM := ActionData.Commitment.FIRM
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
	&"h": [20, 5, 28, 32, 82, 20, FIRM, STUMBLE, 6, 1.4, "heavy"],
	&"bh": [15, 5, 28, 26, 58, 14, FIRM, LAUNCH, 7, 0.3, "launcher"],
	&"dl": [9, 5, 24, 22, 48, 10, FREE, FLINCH, 3, 0.6, "light"],
	&"al1": [9, 4, 18, 18, 34, 6, FREE, FLINCH, 3, 0.2, "aerial"],
	&"al2": [9, 4, 18, 18, 36, 6, FREE, FLINCH, 3, 0.2, "aerial"],
	&"al3": [12, 5, 24, FINISHER, 60, 12, FIRM, KNOCKDOWN, 6, 0.5, "finisher"],
}
## Hardly any step while the blade is lifted, most of it just before and during the hit, planted afterwards.
const MOTION: Dictionary[StringName, Array] = {
	&"l1": [Vector2(0, 0), Vector2(9, 0.1), Vector2(15, 0.95), Vector2(18, 1.0)],
	&"l2": [Vector2(0, 0), Vector2(8, 0.08), Vector2(14, 0.85), Vector2(17, 0.9)],
	&"l3": [Vector2(0, 0), Vector2(10, 0.12), Vector2(17, 1.1), Vector2(20, 1.2)],
	&"l4": [Vector2(0, 0), Vector2(14, 0.15), Vector2(21, 1.45), Vector2(24, 1.6)],
	&"h": [Vector2(0, 0), Vector2(16, 0.1), Vector2(23, 1.25), Vector2(26, 1.4)],
	&"bh": [Vector2(0, 0), Vector2(11, 0.1), Vector2(17, 0.8), Vector2(20, 0.9)],
	# Carries the speed of the dash on.
	&"dl": [Vector2(0, 0), Vector2(6, 0.6), Vector2(12, 1.45), Vector2(16, 1.6)],
	&"al1": [Vector2(0, 0), Vector2(6, 0.05), Vector2(12, 0.45), Vector2(14, 0.5)],
	&"al2": [Vector2(0, 0), Vector2(6, 0.05), Vector2(12, 0.45), Vector2(14, 0.5)],
	&"al3": [Vector2(0, 0), Vector2(9, 0.05), Vector2(15, 0.4), Vector2(17, 0.4)],
}
const STRING: Dictionary[StringName, StringName] = {
	&"l1": &"l2", &"l2": &"l3", &"l3": &"l4", &"al1": &"al2", &"al2": &"al3",
}
const LAUNCH_HEIGHT_M: float = 3.2
const AIR_HOLD_FRAMES: int = 10


func _init() -> void:
	var weapon := WeaponData.new()
	weapon.id = &"greatsword"
	if ResourceLoader.exists(VISUAL):
		weapon.visual_scene = load(VISUAL)
	for slot: StringName in ATTACKS:
		var file: String = FOLDER + "attack_gs_%s.tres" % slot
		_save(_action(slot), file)
		weapon.actions[slot] = load(file)
	_save(weapon, FOLDER + "weapon_greatsword.tres")
	quit()


func _action(slot: StringName) -> ActionData:
	var row: Array = ATTACKS[slot]
	var action := ActionData.new()
	action.id = StringName("gs_" + slot)
	action.animation = action.id
	action.startup_frames = row[0]
	action.active_frames = row[1]
	action.recovery_frames = row[2]
	action.cancel_frame = row[3]
	action.commitment = row[6]
	action.motion_keys = PackedVector2Array(MOTION[slot])
	action.hits = [_hit(slot, action)]
	action.path = PathCurve.bake(GreatswordPoses.of(slot), action, LENGTH_M, RADIUS_M, HANDLE_M)
	if STRING.has(slot):
		action.followups = {InputActions.LIGHT: StringName("gs_" + STRING[slot])}
	action.is_air = slot.begins_with("al")
	action.air_hold_frames = AIR_HOLD_FRAMES if action.is_air else 0
	# Weapon Bible 2: "armour against flinch from L3".
	if slot in [&"l3", &"l4"]:
		action.armour = FLINCH
		action.armour_first_frame = 1
		action.armour_last_frame = action.last_active_frame()
	return action


func _hit(slot: StringName, action: ActionData) -> HitData:
	var row: Array = ATTACKS[slot]
	var hit := HitData.new()
	hit.first_frame = action.startup_frames + 1
	hit.last_frame = action.last_active_frame()
	hit.power = row[4]
	hit.stagger = row[5]
	hit.reaction = row[7]
	hit.hitstop_frames = row[8]
	hit.knockback_m = row[9]
	hit.feedback = load(FEEDBACK % row[10])
	if slot == &"bh":
		hit.flags = HitData.FLAG_LAUNCH
		hit.launch_height_m = LAUNCH_HEIGHT_M
	elif slot == &"al3":
		hit.flags = HitData.FLAG_SLAM
	return hit


func _save(resource: Resource, file: String) -> void:
	var error: Error = ResourceSaver.save(resource, file)
	print(file, " ", error_string(error))
