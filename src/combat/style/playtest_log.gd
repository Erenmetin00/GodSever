class_name PlaytestLog extends RefCounted
## Writes down which combos a tester found (Roadmap, Phase 3: at least 3 different ones in 15 minutes). Local file,
## no network, nothing about the person or the computer. Only in debug builds or when started with FLAG.

const FLAG: String = "--playtest-log"
const FOLDER: String = "user://playtest"
## Longest time without an attack inside a combo.
const PAUSE_FRAMES: float = 45.0
## A crash loses at most this much.
const SAVE_EVERY_SECONDS: float = 30.0

var book := ComboBook.new()
var file_path: String = ""

var _context: CombatContext
var _player: CombatActor
var _defiance: Defiance
var _action: ActionData
var _has_connected: bool = false
## Attacks that were given up before their Active phase, such as H that turns into a charge, are no misses.
var _was_active: bool = false
var _idle_frames: float = 0.0
var _unsaved_seconds: float = 0.0


## Automated runs have no window and must leave no files behind.
static func is_wanted() -> bool:
	if FLAG in OS.get_cmdline_user_args():
		return true
	return OS.is_debug_build() and DisplayServer.get_name() != "headless" and not OS.has_feature("bench")


func _init(folder: String = FOLDER) -> void:
	var time: String = Time.get_datetime_string_from_system().replace(":", "-")
	file_path = folder.path_join("combos_%s.json" % time)


func bind(context: CombatContext, player: CombatActor, defiance: Defiance) -> void:
	_context = context
	_player = player
	_defiance = defiance
	context.action_started.connect(_on_action_started)
	context.hit_resolved.connect(_on_hit_resolved)
	defiance.rewarded.connect(_on_rewarded)


## Once per physics tick, before the director.
func tick(frames: float) -> void:
	book.advance(CombatClock.frames_to_seconds(frames))
	_watch_action(frames)
	_unsaved_seconds += CombatClock.frames_to_seconds(frames)
	if _unsaved_seconds >= SAVE_EVERY_SECONDS and _idle_frames > PAUSE_FRAMES:
		save()


## Call when the room closes.
func finish() -> void:
	_end_action()
	book.pause()
	save()


func summary() -> Dictionary:
	var combos: Array[Dictionary] = []
	for text: String in book.found:
		combos.append({"actions": text.split(" "), "times": book.found[text], "first_at_seconds": snappedf(book.first_seconds[text], 0.1)})
	return {
		"minutes": snappedf(book.seconds / 60.0, 0.01),
		"different_combos": book.different(),
		"combos": combos,
		"actions": book.actions,
		"best_rank": _defiance.config.ranks[_defiance.best_rank].id if _defiance != null else &"",
	}


func save() -> Error:
	_unsaved_seconds = 0.0
	var error: Error = DirAccess.make_dir_recursive_absolute(file_path.get_base_dir())
	if error != OK:
		return error
	var file: FileAccess = FileAccess.open(file_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(summary(), "  "))
	return file.get_error()


func _watch_action(frames: float) -> void:
	var runner: ActionRunner = _player.runner if is_instance_valid(_player) else null
	if runner != null and runner.is_running():
		_idle_frames = 0.0
		_was_active = _was_active or (runner.action == _action and runner.elapsed > _action.startup_frames)
		return
	_end_action()
	var was_short: bool = _idle_frames <= PAUSE_FRAMES
	_idle_frames += frames
	if was_short and _idle_frames > PAUSE_FRAMES:
		book.pause()


func _end_action() -> void:
	if _action != null and _was_active and not _has_connected and not _action.hits.is_empty():
		book.miss(_action.id)
	_action = null


func _on_action_started(actor: CombatActor, action: ActionData) -> void:
	if actor != _player:
		return
	_end_action()
	_action = action
	_has_connected = false
	_was_active = false


func _on_hit_resolved(event: HitEvent) -> void:
	if event.attacker == _player and event.action == _action and event.result.is_contact():
		_has_connected = true


## Defiance decides what succeeded, so both always agree.
func _on_rewarded(id: StringName, _points: float, _freshness: float) -> void:
	book.succeed(id)
