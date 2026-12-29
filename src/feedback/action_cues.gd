class_name ActionCues extends RefCounted
## Sounds that belong to an action before anything is hit: telegraph at its start, swing so that its loudest
## point meets the first active frame. Follows the local time of the actor, so slows and hitstop delay it.

var _config: FeedbackConfig
var _sounds: SoundPlayer
## Swings that have not sounded yet.
var _waiting: Dictionary[CombatActor, ActionData] = {}


func _init(config: FeedbackConfig, sounds: SoundPlayer) -> void:
	_config = config
	_sounds = sounds


func begin(actor: CombatActor, action: ActionData, is_enemy: bool) -> void:
	if action.hits.is_empty():
		return
	_waiting[actor] = action
	if is_enemy:
		var hit: HitData = TelegraphView.next_hit(action, 0.0)
		_sounds.play(_config.telegraphs.get(hit.attack_class, &""), _chest(actor))


func forget(actor: CombatActor) -> void:
	_waiting.erase(actor)


func update() -> void:
	for actor: CombatActor in _waiting.keys():
		var action: ActionData = _waiting[actor]
		if actor.runner == null or actor.runner.action != action:
			_waiting.erase(actor)
			continue
		var id: StringName = _config.swing_for(action)
		if actor.runner.elapsed >= action.startup_frames - _lead_of(id):
			_waiting.erase(actor)
			_sounds.play(id, _chest(actor))


func _lead_of(id: StringName) -> float:
	var event: SoundEvent = _sounds.bank.find(id) if _sounds.bank != null else null
	return event.lead_frames if event != null else 0.0


func _chest(actor: CombatActor) -> Vector3:
	return actor.global_position + Vector3.UP * 1.2
