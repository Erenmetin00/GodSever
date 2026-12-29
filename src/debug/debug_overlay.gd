class_name DebugOverlay extends CanvasLayer
## F3 shows live values of the player, the fight, the lock and the engine. F4 shows hit shapes.
## Reads public contract members only and changes nothing. Any reference may be missing.

const KEY_TOGGLE: Key = KEY_F3
const KEY_HIT_SHAPES: Key = KEY_F4
## Nodes that draw hit and hurt shapes; each has a property `enabled`.
const HIT_VIEWS := &"hit_debug_views"
const NONE := "-"

@export var player: Player
@export var targeting: TargetingService
@export var stepper: FrameStepper

var _combat := CombatReadout.new()
var _shows_hits: bool = false

@onready var _label: Label = %Values


func _ready() -> void:
	visible = false
	set_process(false)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_TOGGLE:
			toggle()
		KEY_HIT_SHAPES:
			toggle_hit_shapes()
		_:
			return
	get_viewport().set_input_as_handled()


func toggle() -> void:
	visible = not visible
	set_process(visible)
	if visible:
		_label.text = describe()


func shows_hit_shapes() -> bool:
	return _shows_hits


func toggle_hit_shapes() -> void:
	_shows_hits = not _shows_hits
	for view: Node in get_tree().get_nodes_in_group(HIT_VIEWS):
		view.set(&"enabled", _shows_hits)
	# Enemies that appear later must follow. Unused, the tool is connected to nothing.
	if _shows_hits:
		get_tree().node_added.connect(_on_node_added)
	else:
		get_tree().node_added.disconnect(_on_node_added)


## Deferred, because a node may join the group in its _ready().
func _on_node_added(node: Node) -> void:
	_enable_view.call_deferred(node)


## Untyped, because the node may be gone by now.
func _enable_view(node: Variant) -> void:
	if is_instance_valid(node) and (node as Node).is_in_group(HIT_VIEWS):
		(node as Node).set(&"enabled", _shows_hits)


func _process(_delta: float) -> void:
	_label.text = describe()


func describe() -> String:
	var lines := PackedStringArray()
	lines.append_array(_player_lines())
	lines.append_array(_combat.lines(player, targeting))
	lines.append("lock       %s" % _lock_text())
	lines.append("debug run  %s, hit shapes %s" % [_stepper_text(), "on" if _shows_hits else "off"])
	lines.append_array(_engine_lines())
	return "\n".join(lines)


func _player_lines() -> PackedStringArray:
	if not is_instance_valid(player):
		return ["player     " + NONE]
	var scale: String = NONE
	if is_instance_valid(player.clock):
		scale = "%.2f" % player.clock.current_scale()
	return [
		"state      %s%s" % [player.current_state(), " (sprint)" if player.is_sprinting() else ""],
		"speed      %.2f m/s, vertical %.2f" % [Vector2(player.velocity.x, player.velocity.z).length(), player.velocity.y],
		"height     %.2f m" % (player.global_position.y if player.is_inside_tree() else player.position.y),
		"dash frame %d" % player.dash_frame(),
		"clock      %s" % scale,
		"buffer     %s" % _buffer_text(),
	]


func _buffer_text() -> String:
	if not is_instance_valid(player.intent_source) or player.intent_source.buffer == null:
		return NONE
	var parts := PackedStringArray()
	for entry: BufferedInput in player.intent_source.buffer.entries():
		parts.append("%s %.1ff" % [entry.action, entry.window_frames - entry.age_frames])
	return "empty" if parts.is_empty() else ", ".join(parts)


func _lock_text() -> String:
	if not is_instance_valid(targeting):
		return NONE
	var target: TargetPoint = targeting.locked_target()
	if not is_instance_valid(target):
		return "none"
	# A marker is usually called "TargetPoint"; its parent says whose it is.
	return "%s/%s" % [target.get_parent().name if target.get_parent() else NONE, target.name]


func _stepper_text() -> String:
	if not is_instance_valid(stepper):
		return NONE
	return "halted" if stepper.is_halted() else "%d%%" % roundi(stepper.speed() * 100.0)


func _engine_lines() -> PackedStringArray:
	return [
		"fps        %d" % Engine.get_frames_per_second(),
		"frame      %.2f ms" % (Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0),
		"physics    %.2f ms, %d ticks/s" % [
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Engine.physics_ticks_per_second],
		"draw calls %d" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
	]
