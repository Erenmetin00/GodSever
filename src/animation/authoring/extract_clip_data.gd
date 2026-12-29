extends SceneTree
## Reads weapon path and forward motion out of the attack clips and compares them with data/weapons/greatsword:
##   godot --headless --path . -s src/animation/authoring/extract_clip_data.gd
##   ... -- --clips=<file.glb>          another file, read directly without an import
##   ... -- --write-path=l1,l2          writes HitPathData of these actions from their clips
##   ... -- --write-motion=l1,l2        writes motion_keys; needs clips whose Root bone travels
## Without a write flag nothing is changed. Exit code 1 = a clip does not fit its action, or a wrong argument.
## At present the clips are derived from the data, not the other way round (docs/phases/phase_3/animation.md).

const WEAPON := "res://data/weapons/greatsword/weapon_greatsword.tres"
const CLIPS := "res://assets/characters/kael/kael.glb"
## Less than this over a whole clip counts as standing in place.
const IN_PLACE_M: float = 0.01

var _model_file: String = CLIPS
var _paths: PackedStringArray
var _motions: PackedStringArray
## Files that were really saved.
var _written: int = 0


func _init() -> void:
	# Global poses need nodes that are inside the tree, and the root is not ready before the first frame.
	_run.call_deferred()


func _run() -> void:
	var weapon: WeaponData = load(WEAPON)
	var error: String = _read_arguments(OS.get_cmdline_user_args(), weapon)
	var model: Node3D = null if error != "" else _load_model(_model_file)
	if model == null:
		print("CLIPS ERROR ", error if error != "" else "cannot read " + _model_file)
		quit(1)
		return
	var sampler: ClipSampler = ClipSampler.create(model)
	root.add_child(sampler)
	var problems: int = 0
	for slot: StringName in weapon.actions:
		problems += _report(sampler, slot, weapon.actions[slot])
	print("CLIPS RESULT actions=%d problems=%d written=%d" % [
		weapon.actions.size(), problems, _written])
	quit(1 if problems > 0 else 0)


func _read_arguments(arguments: PackedStringArray, weapon: WeaponData) -> String:
	for argument: String in arguments:
		var value: String = argument.get_slice("=", 1)
		if argument.begins_with("--clips="):
			_model_file = value
		elif argument.begins_with("--write-path="):
			_paths = value.split(",", false)
		elif argument.begins_with("--write-motion="):
			_motions = value.split(",", false)
		else:
			return "unknown argument " + argument
	for slot: String in _paths + _motions:
		if not weapon.actions.has(StringName(slot)):
			return "unknown action " + slot
	return ""


func _load_model(file: String) -> Node3D:
	if file.begins_with("res://"):
		return (load(file) as PackedScene).instantiate() as Node3D
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(file, state) != OK:
		return null
	return document.generate_scene(state, CombatClock.FRAMES_PER_SECOND) as Node3D


func _report(sampler: ClipSampler, slot: StringName, action: ActionData) -> int:
	var findings: Array[String] = ClipAudit.check(sampler, action)
	for finding: String in findings:
		print("CLIPS PROBLEM ", finding)
	if not sampler.clips.has_animation(action.animation):
		return findings.size()
	var worst: Dictionary = ClipAudit.deviation(sampler, action, 0.0, action.total_frames())
	var between: Dictionary = ClipAudit.deviation(sampler, action, 0.0, action.total_frames(), 0.5)
	var line: String = "CLIPS %-4s path: %.2f cm, %.2f degrees on %d frames, %.1f cm, %.1f degrees between; motion: " % [
		slot, worst.grip_m * 100.0, worst.angle_deg, action.total_frames(), between.grip_m * 100.0, between.angle_deg]
	var travel: PackedFloat32Array = sampler.travel(action.animation)
	var moves: bool = absf(travel[-1]) > IN_PLACE_M
	if moves:
		line += "%.2f m, at most %.1f cm from motion_keys" % [travel[-1], ClipAudit.motion_error(travel, action) * 100.0]
	else:
		line += "clip stands in place"
	print(line)
	return findings.size() + _write(sampler, slot, action, travel if moves else PackedFloat32Array())


## Number of problems. `travel` is empty if the clip stands in place.
func _write(sampler: ClipSampler, slot: StringName, action: ActionData, travel: PackedFloat32Array) -> int:
	var problems: int = 0
	var parts: PackedStringArray = []
	if String(slot) in _paths:
		action.path = sampler.hit_path(action.animation, action.path)
		parts.append("path")
	if String(slot) in _motions and travel.is_empty():
		print("CLIPS PROBLEM %s: no motion to write, the clip stands in place" % slot)
		problems += 1
	elif String(slot) in _motions:
		action.motion_keys = ClipAudit.motion_keys(travel)
		parts.append("motion")
	if parts.is_empty():
		return problems
	var error: Error = ResourceSaver.save(action)
	print("CLIPS WRITTEN %s of %s: %s" % [" and ".join(parts), action.resource_path, error_string(error)])
	if error != OK:
		return problems + 1
	_written += 1
	return problems
