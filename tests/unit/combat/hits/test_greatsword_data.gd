extends GutTest

const WEAPON := "res://data/weapons/greatsword/weapon_greatsword.tres"
const BIBLE := "res://docs/WEAPON_DESIGN_BIBLE.md"
const SLOTS: Array[StringName] = [&"l1", &"l2", &"l3", &"l4", &"pl", &"h", &"hc", &"th", &"bh", &"dl",
		&"al1", &"al2", &"al3", &"ah", &"wa", &"sw"]
const GROUND_STRING: Array[StringName] = [&"l1", &"l2", &"l3", &"l4"]
const AIR_STRING: Array[StringName] = [&"al1", &"al2", &"al3"]
const AIR: Array[StringName] = [&"al1", &"al2", &"al3", &"ah"]
## Attacks that hit only in a part of their active frames (plan, I-22 and I-24).
const PARTLY_ACTIVE: Array[StringName] = [&"ah", &"wa"]
const HOLD_FRAMES: int = 20

var weapon: WeaponData


func before_all() -> void:
	weapon = load(WEAPON)


func _bible_row(slot: StringName) -> PackedStringArray:
	for line: String in FileAccess.get_file_as_string(BIBLE).split("\n"):
		if line.begins_with("| GS-%s |" % slot.to_upper()):
			var cells: PackedStringArray = line.split("|")
			for i: int in cells.size():
				cells[i] = cells[i].strip_edges()
			return cells
	return PackedStringArray()


func _turn(path_a: HitPathData, frame_a: float, path_b: HitPathData, frame_b: float) -> float:
	return rad_to_deg(path_a.direction_at(frame_a).angle_to(path_b.direction_at(frame_b)))


func _tip_speed(path: HitPathData, frame: float) -> float:
	return path.tip_at(frame + 0.5).distance_to(path.tip_at(frame - 0.5))


func test_numbers_equal_the_weapon_bible(slot: StringName = use_parameters(SLOTS)) -> void:
	var action: ActionData = weapon.slot(slot)
	var row: PackedStringArray = _bible_row(slot)
	assert_eq(action.id, StringName("gs_" + slot))
	assert_eq([action.startup_frames, action.active_frames, action.recovery_frames],
			[row[3].to_int(), row[4].to_int(), row[5].to_int()])
	assert_eq(action.cancel_frame, ActionData.FINISHER if row[6] == "—" else row[6].to_int())
	var power: float = 0.0
	var stagger: float = 0.0
	for hit: HitData in action.hits:
		power += hit.power
		stagger += hit.stagger
		if slot not in PARTLY_ACTIVE:
			assert_eq([hit.first_frame, hit.last_frame], [action.startup_frames + 1, action.last_active_frame()])
		assert_not_null(hit.feedback)
	assert_eq([power, stagger], [row[7].to_float(), row[8].to_float()])
	assert_eq(ActionData.Commitment.keys()[action.commitment], row[9])
	assert_eq(action.animation, StringName("kael_gs_" + slot), "plan, contracts")


func test_special_rules() -> void:
	assert_eq(weapon.actions.size(), SLOTS.size())
	for slot: StringName in SLOTS:
		var action: ActionData = weapon.slot(slot)
		assert_eq(action.is_air, slot in AIR, slot)
		assert_eq(action.air_hold_frames, 14 if slot == &"ah" else 10 if action.is_air else 0, slot)
		assert_eq(action.is_launcher(), slot == &"bh", slot)
		assert_eq(action.armour != HitData.Reaction.NONE, slot in [&"l3", &"l4", &"pl"], slot)
		assert_eq(action.is_plunge, slot == &"ah", slot)
		assert_eq(action.priority, 25 if slot == &"wa" else 20, slot)
		assert_eq(action.charge_levels.is_empty(), slot != &"hc", slot)
		assert_eq(action.absorb_last_frame > 0, slot == &"wa", slot)
		assert_eq(action.pause_followup != &"", slot == &"l2", slot)
	assert_eq(weapon.slot(&"bh").hits[0].launch_height_m, 3.2)
	assert_eq(weapon.slot(&"bh").hits[0].reaction, HitData.Reaction.LAUNCH)
	assert_eq(weapon.slot(&"l4").hits[0].reaction, HitData.Reaction.KNOCKDOWN)
	assert_ne(weapon.slot(&"al3").hits[0].flags & HitData.FLAG_SLAM, 0)


func test_hitstop_follows_combat_design() -> void:
	var expected: Dictionary[StringName, int] = {
		&"l4": 6, &"h": 6, &"hc": 6, &"th": 6, &"al3": 6, &"ah": 6, &"wa": 6, &"sw": 6, &"bh": 7}
	for slot: StringName in SLOTS:
		for hit: HitData in weapon.slot(slot).hits:
			assert_eq(hit.hitstop_frames, expected.get(slot, 3), slot)


## Combat Design 6: light 8, heavy 18, launcher 25.
func test_juggle_weight_by_class() -> void:
	var expected: Dictionary[int, float] = {3: 8.0, 6: 18.0, 7: 25.0}
	for slot: StringName in SLOTS:
		for hit: HitData in weapon.slot(slot).hits:
			assert_eq(hit.juggle_weight, expected[hit.hitstop_frames], slot)


func test_pause_branch() -> void:
	var l2: ActionData = weapon.slot(&"l2")
	assert_eq([l2.pause_followup, l2.pause_first_frame, l2.pause_last_frame], [&"gs_pl", 14, 30])
	assert_eq(weapon.find(l2.pause_followup), weapon.slot(&"pl"))


func test_charge() -> void:
	var hc: ActionData = weapon.slot(&"hc")
	assert_eq(hc.charge_levels, PackedVector2Array([Vector2(20, 1.0), Vector2(45, 1.6)]))
	assert_eq(hc.charge_skip_frames, HOLD_FRAMES)
	assert_ne(hc.hits[0].flags & HitData.FLAG_GUARD_CRUSH, 0)


## H turns into the hold after its frame 20, and the hold can be left at any moment after that.
func test_the_charge_hold_connects_to_the_cleave() -> void:
	var h: HitPathData = weapon.slot(&"h").path
	var hc: HitPathData = weapon.slot(&"hc").path
	assert_lt(_turn(h, HOLD_FRAMES, hc, 0.0), 1.0)
	assert_lt(h.grip_at(HOLD_FRAMES).distance_to(hc.grip_at(0.0)), 0.01)
	for frame: int in HOLD_FRAMES + 1:
		assert_lt(_turn(h, HOLD_FRAMES, hc, frame), 8.0, "frame %d" % frame)
		assert_lt(h.grip_at(HOLD_FRAMES).distance_to(hc.grip_at(frame)), 0.08, "frame %d" % frame)
	assert_eq(weapon.slot(&"hc").motion_at(HOLD_FRAMES), 0.0, "no step while holding")


## Falling repeats the last frame before the landing group, so nothing may move there.
func test_plunge() -> void:
	var ah: ActionData = weapon.slot(&"ah")
	assert_eq(ah.hits.size(), 2)
	assert_ne(ah.hits[0].group, ah.hits[1].group)
	assert_eq(ah.hits[0].first_frame, ah.startup_frames + 1)
	assert_eq(ah.hits[0].last_frame + 1, ah.hits[1].first_frame)
	assert_eq(ah.hits[1].last_frame, ah.last_active_frame())
	assert_gt(ah.hits[1].power, ah.hits[0].power, "the landing is the strong part")
	for hit: HitData in ah.hits:
		assert_ne(hit.flags & HitData.FLAG_SLAM, 0)
	var hold: float = ah.hits[1].first_frame - 1.0
	assert_lt(_turn(ah.path, hold - 2.0, ah.path, hold), 0.5)
	assert_lt(ah.path.grip_at(hold - 2.0).distance_to(ah.path.grip_at(hold)), 0.01)
	assert_almost_eq(ah.motion_at(hold - 2.0), ah.motion_at(ah.total_frames()), 0.001)
	assert_lt(ah.path.tip_at(hold).y, 0.0, "the point leads the fall")
	for frame: int in range(ah.last_active_frame(), ah.total_frames() + 1):
		assert_gt(ah.path.tip_at(frame).y, 0.0, "on the ground, frame %d" % frame)


func test_weapon_art() -> void:
	var wa: ActionData = weapon.slot(&"wa")
	assert_eq([wa.absorb_first_frame, wa.absorb_last_frame, wa.absorb_damage_share], [1, 20, 0.5])
	assert_eq(wa.hits.size(), 1)
	assert_gt(wa.hits[0].first_frame, wa.absorb_last_frame, "first absorbs, then strikes")
	assert_eq(wa.hits[0].last_frame, wa.last_active_frame())


## The whole turn lies inside the active frames.
func test_turning_weight_goes_all_the_way_round() -> void:
	var pl: ActionData = weapon.slot(&"pl")
	var turned: float = 0.0
	for frame: int in range(pl.startup_frames, pl.last_active_frame()):
		var from: Vector3 = pl.path.direction_at(frame)
		var to: Vector3 = pl.path.direction_at(frame + 1)
		turned += rad_to_deg(Vector2(from.x, from.z).angle_to(Vector2(to.x, to.z)))
	assert_lt(turned, -360.0, "right to left, one full turn")
	# A Light in the pause arrives while L2 comes back to the guard, or later.
	var l2: ActionData = weapon.slot(&"l2")
	var pressed: float = l2.cancel_frame + l2.pause_first_frame - 1.0
	assert_lt(_turn(l2.path, pressed, pl.path, 0.0), 45.0)


func test_strings_are_linked() -> void:
	for string: Array[StringName] in [GROUND_STRING, AIR_STRING]:
		for i: int in string.size():
			var next: StringName = weapon.slot(string[i]).followups.get(InputActions.LIGHT, &"")
			assert_eq(next, StringName("gs_" + string[i + 1]) if i + 1 < string.size() else &"")
			if next != &"":
				assert_not_null(weapon.find(next))


func test_path_is_well_formed(slot: StringName = use_parameters(SLOTS)) -> void:
	var action: ActionData = weapon.slot(slot)
	var path: HitPathData = action.path
	assert_eq(path.grips.size(), path.frames.size())
	assert_eq(path.directions.size(), path.frames.size())
	assert_eq([path.frames[0], path.frames[-1]], [0.0, float(action.total_frames())])
	for i: int in path.frames.size():
		assert_almost_eq(path.directions[i].length(), 1.0, 0.001)
		if i > 0:
			assert_gt(path.frames[i], path.frames[i - 1])
			assert_lt(rad_to_deg(path.directions[i].angle_to(path.directions[i - 1])), 90.0)
		if not action.is_air:
			assert_gt(minf(path.tip_at(path.frames[i]).y, path.grips[i].y), 0.0, "%s frame %.0f in the ground" % [slot, path.frames[i]])


func test_the_swing_has_weight(slot: StringName = use_parameters(SLOTS)) -> void:
	var action: ActionData = weapon.slot(slot)
	var speeds: Array[float] = []
	for frame: int in range(1, action.total_frames()):
		speeds.append(_tip_speed(action.path, frame))
	var peak: float = speeds.max()
	var peak_frame: int = speeds.find(peak) + 1
	gut.p("%s peak %.2f m/f at %d" % [slot, peak, peak_frame])
	# The weapon art absorbs first and strikes late.
	var before_strike: int = action.hits[0].first_frame - 1
	assert_between(peak_frame, before_strike, action.last_active_frame(), "fastest while it can hit")
	var still: int = 0
	# The hold of a charge is not the calm before the strike.
	for frame: int in range(action.charge_skip_frames + 2, before_strike):
		still += 1 if speeds[frame - 1] < peak * 0.12 else 0
	assert_gt(still, 1, "settles before the strike")
	for frame: int in range(action.last_active_frame() + 8, action.total_frames()):
		assert_lt(speeds[frame - 1], peak * 0.35, "slow recovery, frame %d" % frame)


func test_string_attacks_start_where_the_last_one_ended() -> void:
	for string: Array[StringName] in [GROUND_STRING, AIR_STRING]:
		for i: int in range(1, string.size()):
			var before: ActionData = weapon.slot(string[i - 1])
			var next: HitPathData = weapon.slot(string[i]).path
			var at: float = before.cancel_frame - 1.0
			assert_lt(before.path.grip_at(at).distance_to(next.grip_at(0.0)), 0.1, string[i])
			assert_lt(rad_to_deg(before.path.direction_at(at).angle_to(next.direction_at(0.0))), 8.0, string[i])


func test_the_step_comes_with_the_strike(slot: StringName = use_parameters(SLOTS)) -> void:
	var action: ActionData = weapon.slot(slot)
	var total: float = action.motion_at(action.total_frames())
	if action.is_air:
		assert_between(total, 0.3, 0.6)
	elif slot == &"th":
		assert_almost_eq(total, 5.0, 0.001, "Weapon Bible 2")
	else:
		assert_between(total, 0.899, 1.601)
	assert_almost_eq(action.motion_at(action.last_active_frame() + 4.0), total, 0.001, "planted in recovery")
	# The dash attack keeps the speed of the dash instead, and Breach is the run itself.
	if slot not in [&"dl", &"th"]:
		assert_lt(action.motion_at(action.startup_frames * 0.6), total * 0.2, "little movement while lifting")


func test_directions_differ() -> void:
	var at_front: Dictionary[StringName, Vector3] = {}
	for slot: StringName in SLOTS:
		var path: HitPathData = weapon.slot(slot).path
		var hit: HitData = weapon.slot(slot).hits[0]
		var middle: float = (hit.first_frame - 1.0 + hit.last_frame) * 0.5
		at_front[slot] = path.tip_at(middle + 1.0) - path.tip_at(middle - 1.0)
	assert_lt(at_front[&"l1"].x, -1.0, "right to left")
	assert_lt(at_front[&"l1"].y, -0.4, "downwards")
	assert_gt(at_front[&"l2"].x, 1.0, "left to right")
	assert_almost_eq(at_front[&"l2"].y, 0.0, 0.2)
	assert_gt(at_front[&"l3"].y, 1.0, "rising")
	assert_lt(at_front[&"l4"].y, -1.0, "straight down")
	assert_almost_eq(at_front[&"l4"].x, 0.0, 0.2)
	assert_gt(at_front[&"bh"].y, 1.0, "rising")
	assert_lt(at_front[&"al3"].y, -1.0, "slams down")
	assert_lt(at_front[&"hc"].x, -1.0, "right to left")
	assert_lt(at_front[&"hc"].y, -1.0, "and far down")
	var th: ActionData = weapon.slot(&"th")
	var thrust: Vector3 = th.path.tip_at(th.last_active_frame()) - th.path.tip_at(th.startup_frames)
	assert_lt(thrust.z, -0.8, "a thrust")
	assert_almost_eq(thrust.y, 0.0, 0.1)
	assert_lt(at_front[&"pl"].x, -1.0, "right to left")
	assert_almost_eq(at_front[&"pl"].y, 0.0, 0.3)
	assert_gt(at_front[&"wa"].x, 1.0, "left to right")
	assert_gt(at_front[&"wa"].y, 0.5, "rising")
	assert_gt(at_front[&"sw"].x, 1.0, "left to right")
	assert_lt(at_front[&"sw"].y, -0.8, "falling")
