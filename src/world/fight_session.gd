class_name FightSession extends Node
## What surrounds the fight in the playable room: Defiance and its display, settings, progress, the playtest log.
## Never influences the simulation, apart from the settings the player has chosen.

const DEFIANCE_CONFIG: DefianceConfig = preload("res://data/combat/style/defiance_config.tres")
const HUD_SCENE: PackedScene = preload("res://scenes/ui/defiance_hud.tscn")
## No menu yet, so everything goes into the first slot.
const SLOT: int = 0

var defiance := Defiance.new(DEFIANCE_CONFIG)
var progress := ProgressData.new()
var settings := SettingsData.new()

## Null = nothing is read or written.
var _saves: SaveSlots
var _log: PlaytestLog


## `saves` may be null, for tests and benchmarks.
func begin(room: CombatRoom, saves: SaveSlots) -> void:
	_saves = saves
	if saves != null:
		settings = saves.load_settings()
		progress = saves.load_progress(SLOT)
		if PlaytestLog.is_wanted():
			_log = PlaytestLog.new()
			_log.bind(room.director.context, room.player, defiance)
		GameSpeed.set_share(settings.game_speed)
	settings.apply_to(room.feedback.settings)
	room.director.context.hitstop_scale = settings.hitstop
	room.camera_rig.shot.motion = settings.camera_shake
	room.targeting.moves_on_after_kill = settings.lock_after_kill
	defiance.bind(room.director.context, room.player)
	room.player.revived.connect(defiance.reset)
	room.feedback.bind_defiance(defiance)
	room.encounters.encounter_completed.connect(_on_encounter_completed)
	var hud: DefianceHud = HUD_SCENE.instantiate() as DefianceHud
	add_child(hud)
	hud.bind(defiance)


func tick(frames: float) -> void:
	defiance.tick(frames)
	if _log != null:
		_log.tick(frames)


func _exit_tree() -> void:
	defiance.unbind()
	if _log != null:
		_log.finish()
	if _saves != null:
		_save()
		GameSpeed.set_share(1.0)


func _on_encounter_completed(id: StringName) -> void:
	progress.complete_encounter(id)
	_save()


func _save() -> void:
	progress.note_rank(defiance.best_rank, defiance.config)
	if _saves == null:
		return
	var error: Error = _saves.save_progress(SLOT, progress)
	if error != OK:
		push_warning("Progress was not saved: %s" % error_string(error))
