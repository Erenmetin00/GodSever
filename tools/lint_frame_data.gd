extends SceneTree
## Checks all combat actions: timing, hits, paths, fairness and balance (QA Test Strategy 3).
## Run: godot --headless --path <project> -s tools/lint_frame_data.gd
## Exit code 0 = no errors (warnings are allowed), 1 = errors. No actions at all is an error.

const DATA_FOLDER := "res://data"


func _init() -> void:
	var linter := FrameDataLinter.new()
	linter.run(DATA_FOLDER, FileAccess.get_file_as_string(WeaponTableRules.DOCUMENT))
	for warning: String in linter.warnings:
		print("FRAMEDATA WARNING ", warning)
	for error: String in linter.errors:
		print("FRAMEDATA ERROR ", error)
	print("FRAMEDATA RESULT actions=%d errors=%d warnings=%d" % [
		linter.actions.size(), linter.errors.size(), linter.warnings.size()])
	quit(0 if linter.errors.is_empty() else 1)
