class_name FrameDataLinter extends RefCounted
## Loads all action and weapon data under a folder and applies the rules of this folder to it.
## A finding is a String "path:1: message".

const ENEMY_FOLDER := "enemies"
const WEAPON_FOLDER := "weapons"
const DEFENSE_CONFIG := "res://data/combat/defense_config.tres"

var errors: Array[String] = []
var warnings: Array[String] = []
var actions: Dictionary[String, ActionData] = {}
var weapons: Dictionary[String, WeaponData] = {}

var _root: String


## `root` holds the folders enemies and weapons; `document` is the text of the Weapon Design Bible.
func run(root: String, document: String) -> void:
	_root = root
	_load_folder(root)
	if actions.is_empty():
		errors.append("%s:1: no actions found" % root)
	var table: Dictionary[StringName, Dictionary] = WeaponTableRules.parse(document)
	if table.is_empty():
		errors.append("%s:1: no weapon table found" % WeaponTableRules.DOCUMENT)
	for file: String in actions:
		_check_action(file, table)
	_check_ids()
	_check_followups()
	_check_sequences()
	_check_strings(table)


func _load_folder(folder: String) -> void:
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() != "tres":
			continue
		var path: String = folder.path_join(file)
		var resource: Resource = load(path)
		if resource == null:
			errors.append("%s:1: cannot be loaded" % path)
		elif resource is ActionData:
			actions[path] = resource
		elif resource is WeaponData:
			weapons[path] = resource
		elif file.begins_with(ActionRules.FILE_PREFIX):
			errors.append("%s:1: is not an ActionData" % path)
	for child: String in DirAccess.get_directories_at(folder):
		_load_folder(folder.path_join(child))


func _check_action(file: String, table: Dictionary[StringName, Dictionary]) -> void:
	var action: ActionData = actions[file]
	_report(file, ActionRules.check_name(file, action.id))
	_report(file, ActionRules.check(action))
	if action.hits.is_empty():
		warnings.append("%s:1: has no hits" % file)
	if _is_in(file, ENEMY_FOLDER):
		_report(file, FairnessRules.check(action))
	if _is_in(file, WEAPON_FOLDER):
		_report(file, WeaponTableRules.check(action, table))
		_report(file, FieldRules.check_juggle(action))


func _check_ids() -> void:
	var owners: Dictionary[StringName, String] = {}
	for file: String in actions:
		var id: StringName = actions[file].id
		if owners.has(id):
			errors.append("%s:1: id %s is already used by %s" % [file, id, owners[id]])
		else:
			owners[id] = file


## The runner resolves followups with WeaponData.find(). Actions without a weapon, such as those of enemies,
## may follow actions of their own folder.
func _check_followups() -> void:
	var owned: Array[ActionData] = []
	for file: String in weapons:
		var weapon: WeaponData = weapons[file]
		var ids: Array[StringName] = []
		for slot: StringName in weapon.actions:
			var action: ActionData = weapon.actions[slot]
			if action == null:
				errors.append("%s:1: slot %s is empty" % [file, slot])
			elif action not in actions.values():
				# Built into the weapon file, no other rule would ever see it.
				errors.append("%s:1: slot %s does not point to a file of its own" % [file, slot])
			else:
				owned.append(action)
				ids.append(action.id)
		for action: ActionData in weapon.actions.values():
			if action != null:
				_report(file, _missing_followups(action, ids))
	for file: String in actions:
		if actions[file] not in owned:
			_report(file, _missing_followups(actions[file], _ids_in(file.get_base_dir())))


func _ids_in(folder: String) -> Array[StringName]:
	var ids: Array[StringName] = []
	for file: String in actions:
		if file.get_base_dir() == folder:
			ids.append(actions[file].id)
	return ids


func _missing_followups(action: ActionData, ids: Array[StringName]) -> Array[String]:
	var findings: Array[String] = []
	for id: StringName in action.followups.values() + [action.pause_followup]:
		if id != &"" and id not in ids:
			findings.append("%s continues with %s, which does not exist here" % [action.id, id])
	return findings


func _check_sequences() -> void:
	var config: DefenseConfig = load(DEFENSE_CONFIG)
	for file: String in actions:
		if not _is_in(file, ENEMY_FOLDER):
			continue
		var by_id: Dictionary[StringName, ActionData] = {}
		for other: String in actions:
			if other.get_base_dir() == file.get_base_dir():
				by_id[actions[other].id] = actions[other]
		_report(file, SequenceRules.check(actions[file], by_id, config))


func _check_strings(table: Dictionary[StringName, Dictionary]) -> void:
	var by_id: Dictionary[StringName, ActionData] = {}
	var files: Dictionary[StringName, String] = {}
	for file: String in actions:
		if _is_in(file, WEAPON_FOLDER):
			by_id[actions[file].id] = actions[file]
			files[actions[file].id] = file
	var strings: Dictionary[String, Array] = WeaponTableRules.complete_strings(by_id, table)
	for weapon: String in strings:
		_report(files[StringName(weapon + "_l1")], WeaponTableRules.check_string(strings[weapon]))


func _is_in(file: String, folder: String) -> bool:
	return file.begins_with(_root.path_join(folder) + "/")


func _report(file: String, findings: Array[String]) -> void:
	for finding: String in findings:
		errors.append("%s:1: %s" % [file, finding])
