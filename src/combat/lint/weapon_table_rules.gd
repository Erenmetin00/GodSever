class_name WeaponTableRules extends RefCounted
## Compares weapon actions with the tables of the Weapon Design Bible and checks the balance rule 1.2.

const DOCUMENT := "res://docs/WEAPON_DESIGN_BIBLE.md"
const MIN_STRING_DPS: float = 100.0
const MAX_STRING_DPS: float = 125.0
const MIN_STRING_LENGTH: int = 4
const FRAMES_PER_SECOND: float = 60.0
## Columns after ID and name.
const COLUMNS: Array[String] = ["S", "A", "R", "C", "Pow", "Stg", "Tag"]


## Action id -> {S, A, R, C, Pow, Stg, Tag}. "GS-L1" becomes gs_l1, a cancel of "—" becomes -1.
static func parse(document: String) -> Dictionary[StringName, Dictionary]:
	var result: Dictionary[StringName, Dictionary] = {}
	var id := RegEx.create_from_string("^[A-Z]{2}-[A-Z]+[0-9]?$")
	for line: String in document.split("\n"):
		var cells: PackedStringArray = line.split("|")
		if cells.size() < COLUMNS.size() + 4 or id.search(cells[1].strip_edges()) == null:
			continue
		var row: Dictionary = {}
		for i: int in COLUMNS.size():
			row[COLUMNS[i]] = _value(COLUMNS[i], cells[i + 3].strip_edges())
		result[StringName(cells[1].strip_edges().to_lower().replace("-", "_"))] = row
	return result


static func _value(column: String, text: String) -> Variant:
	if column == "Tag":
		return text
	if column == "C" and text == "—":
		return ActionData.FINISHER
	# NAN equals nothing, so an unreadable cell is reported instead of being taken for 0.
	return text.to_float() if text.is_valid_float() else NAN


static func check(action: ActionData, table: Dictionary[StringName, Dictionary]) -> Array[String]:
	if not table.has(action.id):
		return ["%s is not in the Weapon Design Bible" % action.id]
	var actual: Dictionary = {
		"S": action.startup_frames, "A": action.active_frames, "R": action.recovery_frames,
		"C": action.cancel_frame, "Pow": total_of(action, &"power"), "Stg": total_of(action, &"stagger"),
		"Tag": ActionData.Commitment.keys()[action.commitment],
	}
	var findings: Array[String] = []
	for column: String in COLUMNS:
		var expected: Variant = table[action.id][column]
		var is_same: bool = actual[column] == expected if column == "Tag" \
				else is_equal_approx(float(actual[column]), float(expected))
		if not is_same:
			findings.append("%s is %s, the Weapon Design Bible says %s" % [column, actual[column], expected])
	return findings


## Sum over the hit groups. Windows of one group hit a target only once, so the strongest one counts.
static func total_of(action: ActionData, property: StringName) -> float:
	var groups: Dictionary[int, float] = {}
	for hit: HitData in action.hits:
		if hit != null:
			groups[hit.group] = maxf(groups.get(hit.group, 0.0), hit.get(property))
	var total: float = 0.0
	for value: float in groups.values():
		total += value
	return total


## Weapon prefixes with a complete light string -> its actions in order. The table says how long a string is, so an
## unfinished five-light weapon is not judged by its first four.
static func complete_strings(actions: Dictionary[StringName, ActionData],
		table: Dictionary[StringName, Dictionary]) -> Dictionary[String, Array]:
	var result: Dictionary[String, Array] = {}
	for id: StringName in actions:
		if not id.ends_with("_l1"):
			continue
		var prefix: String = id.trim_suffix("1")
		var string: Array[ActionData] = []
		while actions.has(StringName(prefix + str(string.size() + 1))):
			string.append(actions[StringName(prefix + str(string.size() + 1))])
		var is_complete: bool = not table.has(StringName(prefix + str(string.size() + 1)))
		if string.size() >= MIN_STRING_LENGTH and is_complete:
			result[prefix.trim_suffix("_l")] = string
	return result


## Weapon Design Bible 1.2. The next light plays its first frame on the Cancel frame, so one frame less has passed.
static func string_dps(string: Array) -> float:
	var power: float = 0.0
	var frames: int = 0
	for i: int in string.size():
		var action: ActionData = string[i]
		var is_last: bool = i == string.size() - 1 or action.is_finisher()
		power += total_of(action, &"power")
		frames += action.total_frames() if is_last else action.cancel_frame - 1
	return power / (frames / FRAMES_PER_SECOND) if frames > 0 else 0.0


static func check_string(string: Array) -> Array[String]:
	var dps: float = string_dps(string)
	if dps >= MIN_STRING_DPS and dps <= MAX_STRING_DPS:
		return []
	return ["string DPS is %.1f, must be %d-%d" % [dps, MIN_STRING_DPS, MAX_STRING_DPS]]
