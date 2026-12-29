class_name WeaponBible extends RefCounted
## Reads the Greatsword table of the Weapon Bible, so expectations come from the document and not from the data.

const DOCUMENT := "res://docs/WEAPON_DESIGN_BIBLE.md"
## Actions of Phase 2 (plan, "In scope").
const PHASE_2_SLOTS: Array[StringName] = [
	&"l1", &"l2", &"l3", &"l4", &"h", &"bh", &"dl", &"al1", &"al2", &"al3",
]
const TAGS: Dictionary[String, ActionData.Commitment] = {
	"FREE": ActionData.Commitment.FREE, "FIRM": ActionData.Commitment.FIRM, "COMMIT": ActionData.Commitment.COMMIT,
}


## Slot -> {startup, active, recovery, cancel, power, stagger, tag, notes}. Cancel is -1 for finishers.
static func greatsword() -> Dictionary[StringName, Dictionary]:
	var result: Dictionary[StringName, Dictionary] = {}
	for line: String in FileAccess.get_file_as_string(DOCUMENT).split("\n"):
		var cells: PackedStringArray = line.split("|")
		if cells.size() < 12 or not cells[1].strip_edges().begins_with("GS-"):
			continue
		var slot: String = cells[1].strip_edges().trim_prefix("GS-").to_lower()
		result[StringName(slot)] = {
			startup = cells[3].to_int(), active = cells[4].to_int(), recovery = cells[5].to_int(),
			cancel = cells[6].to_int() if cells[6].strip_edges().is_valid_int() else ActionData.FINISHER,
			power = cells[7].to_float(), stagger = cells[8].to_float(), tag = TAGS[cells[9].strip_edges()],
			notes = cells[10].strip_edges(),
		}
	return result


## Differences between a weapon and the table, for the actions of Phase 2.
static func compare(weapon: WeaponData) -> Array[String]:
	var findings: Array[String] = []
	var table: Dictionary[StringName, Dictionary] = greatsword()
	for slot: StringName in PHASE_2_SLOTS:
		var action: ActionData = weapon.slot(slot)
		if action == null:
			findings.append("%s is missing" % slot)
			continue
		var actual: Dictionary = {
			startup = action.startup_frames, active = action.active_frames, recovery = action.recovery_frames,
			cancel = action.cancel_frame, power = 0.0, stagger = 0.0, tag = action.commitment,
		}
		for hit: HitData in action.hits:
			actual.power += hit.power
			actual.stagger += hit.stagger
		for field: String in actual:
			if not is_equal_approx(float(actual[field]), float(table[slot][field])):
				findings.append("%s: %s is %s, Weapon Bible 2 says %s" % [slot, field, actual[field], table[slot][field]])
		if action.id != StringName("gs_" + slot):
			findings.append("%s: id is %s" % [slot, action.id])
	return findings
