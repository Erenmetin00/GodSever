class_name DefianceHud extends CanvasLayer
## Rank and progress of Defiance at the right edge. Shows, decides nothing. Hidden out of combat.

@export var fade_seconds: float = 0.35
## Stays this long after the last enemy is gone, so the end of a fight can still be read.
@export var linger_seconds: float = 3.0
@export var cut_seconds: float = 0.18
@export var fresh_seconds: float = 0.5
## 0.8 to 1.5 (Game Design 9).
@export_range(0.8, 1.5) var interface_scale: float = 1.0:
	set(value):
		interface_scale = clampf(value, 0.8, 1.5)
		if is_node_ready():
			_panel.scale = Vector2.ONE * interface_scale

var _defiance: Defiance
var _lonely_seconds: float = 0.0
var _shown_rank: int = -1

@onready var _panel: Control = %Panel
@onready var _name: Label = %RankName
@onready var _line: BondLine = %BondLine


func _ready() -> void:
	_panel.modulate.a = 0.0
	_panel.scale = Vector2.ONE * interface_scale


## May be called again for another fight.
func bind(defiance: Defiance) -> void:
	if _defiance != null:
		_defiance.rewarded.disconnect(_on_rewarded)
	_defiance = defiance
	_defiance.rewarded.connect(_on_rewarded)
	_line.bonds = defiance.config.ranks.size() - 1
	_line.cuts = defiance.rank()
	_lonely_seconds = linger_seconds
	_show_name()


func is_shown() -> bool:
	return _panel.modulate.a > 0.0


func shown_name() -> String:
	return _name.text


func _process(delta: float) -> void:
	if _defiance == null:
		return
	_lonely_seconds = 0.0 if _defiance.has_opponent() else _lonely_seconds + delta
	var is_wanted: bool = _defiance.points > 0.0 and _lonely_seconds < linger_seconds
	_panel.modulate.a = move_toward(_panel.modulate.a, 1.0 if is_wanted else 0.0, delta / fade_seconds)
	if not is_shown():
		return
	if _shown_rank != _defiance.rank():
		_show_name()
	_line.filled = _defiance.progress()
	_line.cuts = move_toward(_line.cuts, _defiance.rank(), delta / cut_seconds)
	_line.fresh_opacity = move_toward(_line.fresh_opacity, 0.0, delta / fresh_seconds)
	_line.queue_redraw()


## Called before the points of the reward are drawn, so the old end of the line is still known.
func _on_rewarded(_id: StringName, _points: float, _freshness: float) -> void:
	if _line.fresh_opacity <= 0.0 or _shown_rank != _defiance.rank():
		_line.fresh_from = _line.filled if _shown_rank == _defiance.rank() else 0.0
	_line.fresh_opacity = 1.0


func _show_name() -> void:
	_shown_rank = _defiance.rank()
	_name.text = tr(_defiance.rank_data().name_key)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _defiance != null and is_node_ready():
		_show_name()
