class_name LintSimulationRules extends RefCounted
## What would make a fight unrepeatable or dependent on the frame rate (Phase 2 plan, Contracts).
## Engine.time_scale, Input and velocity are checked for all game code in LintSourceRules.

const SIMULATION: Array[String] = ["src/combat/", "src/actors/"]
## Reads devices, so it lives outside the repeatable part.
const INPUT_FOLDER := "src/actors/player/input/"
## Owns the one generator that recordings store the seed of.
const RANDOM_OWNER := "src/combat/combat_context.gd"

## Functions of the global generator, and Array methods that use it without saying so.
const GLOBAL_RANDOM := "(?<![\\w.])(?:randf|randi|randf_range|randi_range|randfn|randomize|seed|rand_from_seed)\\s*\\("
const HIDDEN_RANDOM := "\\.(?:shuffle|pick_random)\\s*\\("
const OWN_RANDOM := "\\bRandomNumberGenerator\\.new\\("
const PROCESS := "^\\s*func _process\\s*\\("


static func check(path: String, text: String) -> Array[String]:
	var findings: Array[String] = []
	if not is_simulation(path):
		return findings
	var lines: PackedStringArray = LintSourceRules.code_lines(text)
	for i: int in lines.size():
		var place: String = "%s:%d: " % [path, i + 1]
		if _has(GLOBAL_RANDOM, lines[i]) or _has(HIDDEN_RANDOM, lines[i]):
			findings.append(place + "global randomness, use context.random")
		if _has(OWN_RANDOM, lines[i]) and path != RANDOM_OWNER:
			findings.append(place + "own random generator, use context.random")
		if _has(PROCESS, lines[i]):
			findings.append(place + "_process in a simulation class")
	return findings


## Scripts below Visual are named *visual*; they may run per rendered frame because they decide nothing.
static func is_simulation(path: String) -> bool:
	return (SIMULATION.any(func(folder: String) -> bool: return path.begins_with(folder))
		and not path.begins_with(INPUT_FOLDER) and not path.get_file().contains("visual"))


static func _has(pattern: String, line: String) -> bool:
	return RegEx.create_from_string(pattern).search(line) != null
