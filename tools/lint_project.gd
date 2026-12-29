extends SceneTree
## Checks the rules of AGENTS.md and Technical Architecture that a machine can check.
## Run: godot --headless --path <project> -s tools/lint_project.gd
## Exit code 0 = no errors (warnings are allowed), 1 = errors.

const SKIPPED_FOLDERS: Array[String] = ["addons", "build", "reports"]
const NAMED_EXTENSIONS: Array[String] = ["gd", "tscn", "tres", "gdshader"]

var _errors: Array[String] = []
var _warnings: Array[String] = []


func _init() -> void:
	var files: Array[String] = _files_under("res://")
	var scripts: int = 0
	for file: String in files:
		if file.get_extension() == "gd":
			scripts += 1
			_check_script(file)
		else:
			_errors.append_array(LintSourceRules.check_names(file, ""))
	_check_project()
	if scripts == 0:
		_errors.append("no scripts found, the linter looked in the wrong place")
	for warning: String in _warnings:
		print("LINT WARNING ", warning)
	for error: String in _errors:
		print("LINT ERROR ", error)
	print("LINT RESULT scripts=%d errors=%d warnings=%d" % [scripts, _errors.size(), _warnings.size()])
	quit(0 if _errors.is_empty() else 1)


func _check_script(file: String) -> void:
	var text: String = FileAccess.get_file_as_string("res://" + file).replace("\r\n", "\n")
	var length: Dictionary = LintSourceRules.check_length(file, text)
	if length.has("error"):
		_errors.append(length.error)
	if length.has("warning"):
		_warnings.append(length.warning)
	_errors.append_array(LintSourceRules.check_functions(file, text))
	_errors.append_array(LintSourceRules.check_names(file, text))
	_errors.append_array(LintSourceRules.check_access(file, text))
	_errors.append_array(LintSimulationRules.check(file, text))


func _check_project() -> void:
	var settings := ConfigFile.new()
	if settings.load("res://project.godot") != OK:
		_errors.append("project.godot:1: cannot be read")
	_errors.append_array(LintProjectRules.check_autoloads(settings))
	var document: String = FileAccess.get_file_as_string(LintProjectRules.DESIGN_DOCUMENT)
	var config: Resource = load(LintProjectRules.MOVEMENT_CONFIG)
	if config == null:
		_errors.append("data/player/movement_config.tres:1: cannot be loaded")
		return
	_errors.append_array(LintProjectRules.check_movement(document, config))


## Paths relative to the project. Hidden folders such as .godot and .worktrees are left out.
func _files_under(folder: String) -> Array[String]:
	var result: Array[String] = []
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() in NAMED_EXTENSIONS:
			result.append(folder.path_join(file).trim_prefix("res://"))
	for child: String in DirAccess.get_directories_at(folder):
		if not child.begins_with(".") and not (folder == "res://" and child in SKIPPED_FOLDERS):
			result.append_array(_files_under(folder.path_join(child)))
	return result
