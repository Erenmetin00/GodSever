class_name LintProjectRules extends RefCounted
## Rules about project settings and data.

## Technical Architecture 6.1, complete list.
const ALLOWED_AUTOLOADS: Array[String] = [
	"Settings", "SaveService", "SceneRouter", "AudioService", "PoolService", "GameState", "DebugService",
]
const DESIGN_DOCUMENT := "res://docs/COMBAT_DESIGN.md"
const MOVEMENT_CONFIG := "res://data/player/movement_config.tres"
## Row of the table in Combat Design 4 -> the numbers in it, in order.
## "" marks a number that is a result or belongs to another file.
const MOVEMENT_ROWS: Dictionary[String, Array] = {
	"Run / sprint speed": ["run_speed", "sprint_speed"],
	"Ground acceleration / turn": ["acceleration_frames", "turn_speed_deg"],
	"Jump height, time to apex": ["", "", "rise_gravity", "jump_speed"],
	"Fall gravity multiplier": ["fall_gravity_multiplier"],
	"Double jump": ["air_jumps", "double_jump_height_m"],
	"Coyote time / jump buffer": ["coyote_frames", ""],
	"Ground dash": ["ground_dash_frames", "ground_dash_distance_m"],
	"Air dash": ["air_dash_frames", "air_dash_distance_m", "", "", "air_dashes"],
}


static func check_autoloads(settings: ConfigFile) -> Array[String]:
	var findings: Array[String] = []
	if settings.has_section("autoload"):
		for autoload: String in settings.get_section_keys("autoload"):
			if autoload not in ALLOWED_AUTOLOADS:
				findings.append("project.godot:1: autoload %s is not in Technical Architecture 6.1" % autoload)
	return findings


## First cell -> numbers of the second cell, for every table row under the given heading.
static func table_numbers(document: String, heading: String) -> Dictionary[String, PackedFloat64Array]:
	var result: Dictionary[String, PackedFloat64Array] = {}
	var number := RegEx.create_from_string("(?<![\\w.])\\d+(?:\\.\\d+)?")
	var inside: bool = false
	for line: String in document.split("\n"):
		if line.begins_with("## "):
			inside = line.strip_edges() == heading
		var cells: PackedStringArray = line.split("|")
		if not inside or cells.size() < 4:
			continue
		var numbers := PackedFloat64Array()
		for found: RegExMatch in number.search_all(cells[2]):
			numbers.append(found.get_string().to_float())
		result[cells[1].strip_edges()] = numbers
	return result


static func check_movement(document: String, config: Resource) -> Array[String]:
	var findings: Array[String] = []
	var table: Dictionary[String, PackedFloat64Array] = table_numbers(document, "## 4. Movement numbers")
	for row: String in MOVEMENT_ROWS:
		var names: Array = MOVEMENT_ROWS[row]
		var numbers: PackedFloat64Array = table.get(row, PackedFloat64Array())
		if numbers.size() < names.size():
			findings.append("docs/COMBAT_DESIGN.md:1: row '%s' is missing or has changed its form" % row)
			continue
		for i: int in names.size():
			if names[i] == "":
				continue
			var value: Variant = config.get(names[i] as String)
			if value == null or not is_equal_approx(float(value), numbers[i]):
				findings.append("data/player/movement_config.tres:1: %s is %s, Combat Design 4 says %s" % [
					names[i], value, numbers[i]])
	return findings
