extends SceneTree
## Compares data/weapons/greatsword/*.tres with the authoring source (GreatswordTable, GreatswordPoses) and writes
## only the actions that are named:
##   godot --headless --path . -s src/weapons/authoring/bake_greatsword.gd
##   godot --headless --path . -s src/weapons/authoring/bake_greatsword.gd -- --write=pl,hc
## The .tres files are the truth. A difference usually means that a file was tuned by hand; take the value over into
## the source before writing that action. Exit code 1 = files and source differ, or a wrong argument.

const FOLDER := "res://data/weapons/greatsword/"
const WEAPON := FOLDER + "weapon_greatsword.tres"
const WRITE := "--write="


func _init() -> void:
	var chosen: Array[StringName] = slots_to_write(OS.get_cmdline_user_args())
	var differences: int = 0
	for slot: StringName in chosen:
		if not GreatswordTable.ATTACKS.has(slot):
			print("BAKE ERROR unknown action ", slot)
			quit(1)
			return
	for slot: StringName in GreatswordTable.ATTACKS:
		var source: ActionData = GreatswordTable.action(slot)
		var findings: Array[String] = _compare(slot, source)
		for finding: String in findings:
			print("BAKE DIFFERENCE ", slot, " ", finding)
		if slot in chosen:
			_write(slot, source)
		elif not findings.is_empty():
			differences += 1
	print("BAKE RESULT written=%d different=%d" % [chosen.size(), differences])
	quit(1 if differences > 0 else 0)


## Without the flag nothing is ever written, and there is no "all" on purpose.
static func slots_to_write(arguments: PackedStringArray) -> Array[StringName]:
	var result: Array[StringName] = []
	for argument: String in arguments:
		if argument.begins_with(WRITE):
			for slot: String in argument.trim_prefix(WRITE).split(",", false):
				result.append(StringName(slot.strip_edges()))
	return result


func _file_of(slot: StringName) -> String:
	return FOLDER + "attack_gs_%s.tres" % slot


func _compare(slot: StringName, source: ActionData) -> Array[String]:
	if not ResourceLoader.exists(_file_of(slot)):
		return ["has no file yet"]
	return ActionDiff.compare(load(_file_of(slot)), source)


func _write(slot: StringName, source: ActionData) -> void:
	_save(source, _file_of(slot))
	var weapon: WeaponData = load(WEAPON)
	if weapon.actions.has(slot):
		return
	source.take_over_path(_file_of(slot))
	weapon.actions[slot] = source
	_save(weapon, WEAPON)


func _save(resource: Resource, file: String) -> void:
	var error: Error = ResourceSaver.save(resource, file)
	print("BAKE WRITE ", file, " ", error_string(error))
