class_name LintSourceRules extends RefCounted
## Rules about script text. Pure functions from text to findings, tested without files.
## A finding is a String "path:line: message".

const MAX_LINES: int = 500
const WARN_LINES: int = 300
const MAX_FUNCTION_LINES: int = 40

const INPUT_ALLOWED: Array[String] = ["src/actors/player/input/", "src/debug/"]
const MOUSE_MODE_ALLOWED: Array[String] = ["src/world/", "src/ui/"]
## Technical Architecture 6.4: accessibility speed option and debugging.
const TIME_SCALE_ALLOWED: Array[String] = ["src/core/settings/", "src/debug/"]
## The one place that passes the speed option on to the simulation. It may read, not write.
const TIME_SCALE_READER := "src/core/combat_clock.gd"


## Text without comments and without the contents of strings, line by line.
static func code_lines(text: String) -> PackedStringArray:
	var result := PackedStringArray()
	var multiline := RegEx.create_from_string("(?s)\"\"\".*?\"\"\"|'''.*?'''")
	var blanked: String = text
	for found: RegExMatch in multiline.search_all(text):
		blanked = blanked.replace(found.get_string(), "\n".repeat(found.get_string().count("\n")))
	var strings := RegEx.create_from_string("\"(?:\\\\.|[^\"\\\\])*\"|'(?:\\\\.|[^'\\\\])*'|#.*")
	for line: String in blanked.split("\n"):
		var clean: String = line
		for found: RegExMatch in strings.search_all(line):
			var part: String = found.get_string()
			clean = clean.replace(part, "" if part.begins_with("#") else "\"\"")
		result.append(clean)
	return result


static func check_length(path: String, text: String) -> Dictionary:
	var count: int = text.strip_edges(false, true).split("\n").size()
	if count > MAX_LINES:
		return {error = "%s:1: %d lines, limit is %d" % [path, count, MAX_LINES]}
	if count > WARN_LINES:
		return {warning = "%s:1: %d lines, more than %d" % [path, count, WARN_LINES]}
	return {}


## A function ends before the next line that is indented no deeper than its `func`.
static func check_functions(path: String, text: String) -> Array[String]:
	var findings: Array[String] = []
	var lines: PackedStringArray = code_lines(text)
	var header := RegEx.create_from_string("^(\\t*)(?:static )?func (\\w+)")
	for start: int in lines.size():
		var found: RegExMatch = header.search(lines[start])
		if found == null:
			continue
		var last: int = _last_line_of(lines, start, found.get_string(1).length())
		var length: int = last - start + 1
		if length > MAX_FUNCTION_LINES:
			findings.append("%s:%d: %s has %d lines, limit is %d" % [
				path, start + 1, found.get_string(2), length, MAX_FUNCTION_LINES])
	return findings


static func _last_line_of(lines: PackedStringArray, start: int, indent: int) -> int:
	var last: int = start
	var open_brackets: int = 0
	for i: int in range(start, lines.size()):
		var line: String = lines[i]
		if line.strip_edges().is_empty():
			continue
		var depth: int = line.length() - line.lstrip("\t").length()
		if i > start and depth <= indent and open_brackets == 0 and not line.strip_edges().begins_with(")"):
			break
		last = i
		open_brackets += line.count("(") + line.count("[") + line.count("{")
		open_brackets -= line.count(")") + line.count("]") + line.count("}")
	return last


static func check_names(path: String, text: String) -> Array[String]:
	var findings: Array[String] = []
	if not RegEx.create_from_string("^[a-z][a-z0-9]*(_[a-z0-9]+)*\\.[a-z]+$").search(path.get_file()):
		findings.append("%s:1: file name is not snake_case" % path)
	var classes := RegEx.create_from_string("^\\s*(?:@abstract )?(?:class_name|class) (\\w+)")
	var lines: PackedStringArray = code_lines(text)
	for i: int in lines.size():
		var found: RegExMatch = classes.search(lines[i])
		if found and not RegEx.create_from_string("^[A-Z][A-Za-z0-9]*$").search(found.get_string(1)):
			findings.append("%s:%d: class %s is not PascalCase" % [path, i + 1, found.get_string(1)])
	return findings


## Who may write velocity, read devices and change time. Only game code is bound by this.
static func check_access(path: String, text: String) -> Array[String]:
	var findings: Array[String] = []
	if not path.begins_with("src/"):
		return findings
	var assignment := RegEx.create_from_string("(?<!\\w)velocity(?:\\.[xyz])?\\s*(?:[-+*/]=|=(?!=))")
	var by_name := RegEx.create_from_string("\\bset(?:_deferred|_indexed)?\\(\\s*[&^]?[\"']velocity")
	var device := RegEx.create_from_string("(?<![\\w.])Input\\.(\\w+)")
	var raw: PackedStringArray = text.split("\n")
	var lines: PackedStringArray = code_lines(text)
	for i: int in lines.size():
		var place: String = "%s:%d: " % [path, i + 1]
		var writes: bool = assignment.search(lines[i]) != null
		writes = writes or (by_name.search(raw[i]) != null and lines[i].contains("set"))
		if writes and path.get_file() != "motor.gd":
			findings.append(place + "velocity is written outside Motor")
		if _misuses_time_scale(path, lines[i]):
			findings.append(place + "Engine.time_scale outside the speed option and debugging")
		for found: RegExMatch in device.search_all(lines[i]):
			if not _may_use_input(path, found.get_string(1)):
				findings.append(place + "Input singleton outside the input folder")
	return findings


static func _misuses_time_scale(path: String, line: String) -> bool:
	if not line.contains("Engine.time_scale") or _is_under(path, TIME_SCALE_ALLOWED):
		return false
	var writes: bool = RegEx.create_from_string("Engine\\.time_scale\\s*(?:[-+*/]=|=(?!=))").search(line) != null
	return writes or path != TIME_SCALE_READER


static func _may_use_input(path: String, member: String) -> bool:
	if _is_under(path, INPUT_ALLOWED):
		return true
	return _is_under(path, MOUSE_MODE_ALLOWED) and member.to_lower().contains("mouse_mode")


static func _is_under(path: String, folders: Array[String]) -> bool:
	return folders.any(func(folder: String) -> bool: return path.begins_with(folder))
