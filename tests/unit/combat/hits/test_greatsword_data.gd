extends GutTest

const WEAPON := "res://data/weapons/greatsword/weapon_greatsword.tres"
const BIBLE := "res://docs/WEAPON_DESIGN_BIBLE.md"
const SLOTS: Array[StringName] = [&"l1", &"l2", &"l3", &"l4", &"h", &"bh", &"dl", &"al1", &"al2", &"al3"]
const GROUND_STRING: Array[StringName] = [&"l1", &"l2", &"l3", &"l4"]
const AIR_STRING: Array[StringName] = [&"al1", &"al2", &"al3"]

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
		assert_eq([hit.first_frame, hit.last_frame], [action.startup_frames + 1, action.last_active_frame()])
		assert_not_null(hit.feedback)
	assert_eq([power, stagger], [row[7].to_float(), row[8].to_float()])
	assert_eq(ActionData.Commitment.keys()[action.commitment], row[9])


func test_special_rules() -> void:
	assert_eq(weapon.actions.size(), SLOTS.size())
	for slot: StringName in SLOTS:
		var action: ActionData = weapon.slot(slot)
		assert_eq(action.is_air, slot.begins_with("al"), slot)
		assert_eq(action.air_hold_frames, 10 if action.is_air else 0, slot)
		assert_eq(action.is_launcher(), slot == &"bh", slot)
		assert_eq(action.armour != HitData.Reaction.NONE, slot in [&"l3", &"l4"], slot)
	assert_eq(weapon.slot(&"bh").hits[0].launch_height_m, 3.2)
	assert_eq(weapon.slot(&"bh").hits[0].reaction, HitData.Reaction.LAUNCH)
	assert_eq(weapon.slot(&"l4").hits[0].reaction, HitData.Reaction.KNOCKDOWN)
	assert_ne(weapon.slot(&"al3").hits[0].flags & HitData.FLAG_SLAM, 0)


func test_hitstop_follows_combat_design() -> void:
	var expected: Dictionary[StringName, int] = {&"l4": 6, &"h": 6, &"al3": 6, &"bh": 7}
	for slot: StringName in SLOTS:
		assert_eq(weapon.slot(slot).hits[0].hitstop_frames, expected.get(slot, 3), slot)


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
	assert_between(peak_frame, action.startup_frames, action.last_active_frame(), "fastest while it can hit")
	var still: int = 0
	for frame: int in range(2, action.startup_frames):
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
	else:
		assert_between(total, 0.899, 1.601)
	assert_almost_eq(action.motion_at(action.last_active_frame() + 4.0), total, 0.001, "planted in recovery")
	# The dash attack keeps the speed of the dash instead.
	if slot != &"dl":
		assert_lt(action.motion_at(action.startup_frames * 0.6), total * 0.2, "little movement while lifting")


func test_directions_differ() -> void:
	var at_front: Dictionary[StringName, Vector3] = {}
	for slot: StringName in SLOTS:
		var path: HitPathData = weapon.slot(slot).path
		var middle: float = weapon.slot(slot).startup_frames + weapon.slot(slot).active_frames * 0.5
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
