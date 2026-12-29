class_name CombatReadout extends RefCounted
## Text about actions, defence, the opponent and the last hit for the debug overlay.
## Reads public contract members only. Scenes may lack any part, so everything is asked for by name.

const NONE := "-"

var _timeline := ActionTimeline.new()
var _context: CombatContext
var _last_hit: String = NONE


func lines(player: Object, targeting: TargetingService) -> PackedStringArray:
	var result := PackedStringArray()
	_listen_to(_member(player, &"context") as CombatContext)
	result.append_array(_action_lines(_member(player, &"runner") as ActionRunner))
	result.append("defence    %s" % _defence_text(_member(player, &"defense") as DefenseComponent))
	result.append("health     %s" % _health_text(player))
	result.append("opponent   %s" % _opponent_text(_opponent(player, targeting), player))
	result.append("last hit   %s" % _last_hit)
	return result


func _action_lines(runner: ActionRunner) -> PackedStringArray:
	if runner == null or not runner.is_running():
		return ["action     " + NONE]
	var result := PackedStringArray(["action     %s" % _action_text(runner)])
	result.append_array(_timeline.lines(runner))
	return result


static func _action_text(runner: ActionRunner) -> String:
	if runner == null or not runner.is_running():
		return NONE
	return "%s %d/%d %s%s" % [runner.action.id, runner.frame(), runner.action.total_frames(),
		ActionRunner.Phase.find_key(runner.phase()), ", connected" if runner.has_connected() else ""]


static func _defence_text(defense: DefenseComponent) -> String:
	if defense == null:
		return NONE
	var state: DefenceState = defense.snapshot()
	var parts := PackedStringArray()
	if state.is_dead:
		parts.append("dead")
	if state.is_immune:
		parts.append("IMMUNE")
	if state.dodge != DefenceState.Dodge.NONE:
		parts.append(_dodge_text(state, defense.config))
	if state.guard_frame > 0:
		parts.append(_guard_text(state, defense.config))
	if state.armour != HitData.Reaction.NONE:
		parts.append("armour %s" % HitData.Reaction.find_key(state.armour))
	if state.is_broken:
		parts.append("BROKEN")
	if defense.has_riposte():
		parts.append("RIPOSTE")
	return "open" if parts.is_empty() else ", ".join(parts)


static func _dodge_text(state: DefenceState, config: DefenseConfig) -> String:
	var is_air: bool = state.dodge == DefenceState.Dodge.AIR
	var effect: String = ""
	if config != null and _inside(state.dodge_frame, config.air_perfect if is_air else config.ground_perfect):
		effect = " PERFECT"
	elif config != null and _inside(state.dodge_frame, config.air_iframes if is_air else config.ground_iframes):
		effect = " I-FRAMES"
	return "%s dash %d%s" % ["air" if is_air else "ground", state.dodge_frame, effect]


static func _guard_text(state: DefenceState, config: DefenseConfig) -> String:
	var narrowed: String = " (narrowed)" if state.is_parry_narrowed else ""
	if config == null:
		return "guard %d%s" % [state.guard_frame, narrowed]
	var window: Vector2i = config.parry_window_narrowed if state.is_parry_narrowed else config.parry_window
	return "guard %d%s%s" % [state.guard_frame, " PARRY" if _inside(state.guard_frame, window) else "", narrowed]


static func _inside(frame: int, window: Vector2i) -> bool:
	return frame >= window.x and frame <= window.y


static func _health_text(actor: Object) -> String:
	var health := _member(actor, &"health") as HealthComponent
	var text: String = NONE if health == null else "%.0f/%.0f" % [health.current, health.maximum]
	var poise := _member(actor, &"poise") as PoiseComponent
	return text if poise == null else "%s, poise %.0f/%.0f" % [text, poise.current, poise.maximum]


static func _opponent_text(actor: CombatActor, player: Object) -> String:
	if actor == null:
		return NONE
	var distance: float = 0.0
	if player is Node3D and (player as Node3D).is_inside_tree() and actor.is_inside_tree():
		distance = (player as Node3D).global_position.distance_to(actor.global_position)
	return "%s %.1f m, health %s\n           %s, %s" % [
		actor.name, distance, _health_text(actor), _action_text(actor.runner), _defence_text(actor.defense)]


## The locked actor, otherwise the nearest one.
func _opponent(player: Object, targeting: TargetingService) -> CombatActor:
	var node: Node = targeting.locked_target() if is_instance_valid(targeting) else null
	while node != null and not node is CombatActor:
		node = node.get_parent()
	if node != null:
		return node as CombatActor
	var from := player as CombatActor
	if from == null or _context == null or not from.is_inside_tree():
		return null
	var nearest: CombatActor = null
	for actor: CombatActor in _context.opponents_of(from):
		var gap: float = from.global_position.distance_squared_to(actor.global_position)
		if nearest == null or gap < from.global_position.distance_squared_to(nearest.global_position):
			nearest = actor
	return nearest


func _listen_to(context: CombatContext) -> void:
	if context == _context:
		return
	if _context != null:
		_context.hit_resolved.disconnect(_on_hit)
	_context = context
	if _context != null:
		_context.hit_resolved.connect(_on_hit)


func _on_hit(event: HitEvent) -> void:
	var result: HitResult = event.result
	_last_hit = "%s > %s, %s: %s, %.1f damage, %.1f stagger, %s, %.0ff hitstop" % [
		event.attacker.name, event.defender.name, event.action.id if event.action != null else &"?",
		HitResult.Outcome.find_key(result.outcome), result.damage, result.stagger,
		HitData.Reaction.find_key(result.reaction), result.hitstop_frames]


static func _member(object: Object, member: StringName) -> Object:
	if not is_instance_valid(object) or not member in object:
		return null
	var value: Variant = object.get(member)
	return value as Object if is_instance_valid(value) else null
