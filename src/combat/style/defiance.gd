class_name Defiance extends RefCounted
## Style ranking (Combat Design 10). Listens to the fight and never changes it: rank gives resources and grades,
## never damage. Deterministic, all numbers come from DefianceConfig.
##
## What counts once (plan I-33, K-23): an action when it first connects, and an attack of an enemy when it is first
## answered perfectly, no matter how many of its hits are negated.

signal rank_changed(previous: int, current: int)
## After freshness and before the cap. `id` is the action or the kind of success.
signal rewarded(id: StringName, points: float, freshness: float)

var config: DefianceConfig
var points: float = 0.0
## Highest rank since the start, survives reset().
var best_rank: int = 0

var _context: CombatContext
var _player: CombatActor
var _rank: int = 0
## Ids of the last rewarded actions, oldest first.
var _recent: Array[StringName] = []
var _action: ActionData
var _has_counted: bool = false
## Enemies whose running attack has already been answered.
var _answered: Dictionary[CombatActor, bool] = {}
var _hold_frames: float = 0.0


func _init(defiance_config: DefianceConfig) -> void:
	config = defiance_config


## Binding again replaces the old fight.
func bind(context: CombatContext, player: CombatActor) -> void:
	unbind()
	_context = context
	_player = player
	context.action_started.connect(_on_action_started)
	context.hit_resolved.connect(_on_hit_resolved)
	context.severed.connect(_on_severed)
	context.actor_removed.connect(_on_actor_removed)


func unbind() -> void:
	if _context == null:
		return
	_context.action_started.disconnect(_on_action_started)
	_context.hit_resolved.disconnect(_on_hit_resolved)
	_context.severed.disconnect(_on_severed)
	_context.actor_removed.disconnect(_on_actor_removed)
	_context = null
	_player = null
	_answered.clear()


## Once per physics tick with real frames (CombatClock.frames_per_tick()).
func tick(frames: float) -> void:
	if points <= 0.0 or not has_opponent():
		return
	var lowest: float = config.ranks[_rank].points if _hold_frames > 0.0 else 0.0
	_hold_frames = maxf(_hold_frames - frames, 0.0)
	var loss: float = config.ranks[_rank].decay_per_second * CombatClock.frames_to_seconds(frames)
	_set_points(maxf(points - loss, minf(lowest, points)))


func rank() -> int:
	return _rank


func rank_data() -> DefianceRank:
	return config.ranks[_rank]


## 0..1 of the way to the next rank; at the highest rank of the way to the most points possible.
func progress() -> float:
	var from: float = config.ranks[_rank].points
	var to: float = config.ranks[_rank + 1].points if _rank + 1 < config.ranks.size() else config.max_points
	return clampf(inverse_lerp(from, to, points), 0.0, 1.0)


## For the Ichor gain of Phase 4.
func ichor_mult() -> float:
	return rank_data().ichor_mult


## Whether an enemy could be hit now. Without one nothing decays, so transitions of bosses do not punish.
func has_opponent() -> bool:
	if _context == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		return false
	return _context.opponents_of(_player).any(_is_attackable)


## A new attempt. The best rank stays.
func reset() -> void:
	_recent.clear()
	_answered.clear()
	_action = null
	_hold_frames = 0.0
	_set_points(0.0)


func _is_attackable(enemy: CombatActor) -> bool:
	if not enemy.is_inside_tree() or enemy.defense.snapshot().is_immune:
		return false
	return _player.global_position.distance_to(enemy.global_position) <= config.attackable_range_m


func _on_action_started(actor: CombatActor, action: ActionData) -> void:
	if actor == _player:
		_action = action
		_has_counted = false
	else:
		_answered.erase(actor)


func _on_hit_resolved(event: HitEvent) -> void:
	if event.attacker == _player:
		_note_own_hit(event)
	elif event.defender == _player:
		_note_enemy_hit(event)


func _note_own_hit(event: HitEvent) -> void:
	if not event.result.is_contact() or event.request.hit.flags & HitData.FLAG_DERIVED != 0:
		return
	# Bound in the middle of an action: the hit itself tells which one it is.
	if event.action != _action:
		_action = event.action
		_has_counted = false
	if _has_counted or _action == null:
		return
	_has_counted = true
	_reward(_action.id, config.kind_of(_action))


func _note_enemy_hit(event: HitEvent) -> void:
	match event.result.outcome:
		HitResult.Outcome.PERFECT_DODGE:
			_answer(event.attacker, DefianceConfig.PERFECT_DODGE)
		HitResult.Outcome.PERFECT_PARRY:
			_answer(event.attacker, DefianceConfig.PERFECT_PARRY)
		HitResult.Outcome.HIT, HitResult.Outcome.GUARD_BROKEN:
			# A stance that swallows a hit has done its work: no gain, no loss.
			if not event.result.was_absorbed:
				_drop()


func _answer(attacker: CombatActor, kind: StringName) -> void:
	if _answered.has(attacker):
		return
	_answered[attacker] = true
	_reward(kind, kind)


func _on_severed(attacker: CombatActor, _victim: CombatActor) -> void:
	if attacker == _player:
		_reward(DefianceConfig.SEVER, DefianceConfig.SEVER)


func _on_actor_removed(actor: CombatActor) -> void:
	_answered.erase(actor)


func _reward(id: StringName, kind: StringName) -> void:
	_recent.append(id)
	while _recent.size() > config.freshness_window:
		_recent.pop_front()
	var share: float = config.freshness_of(_recent.count(id))
	var gain: float = config.points.get(kind, 0.0) * share
	_set_points(minf(points + gain, config.max_points))
	rewarded.emit(id, gain, share)


## One rank down, to its threshold. In the lowest rank the points of the way up are lost.
func _drop() -> void:
	_hold_frames = 0.0
	_set_points(config.ranks[maxi(_rank - 1, 0)].points)


func _set_points(value: float) -> void:
	points = value
	var previous: int = _rank
	_rank = config.rank_at(points)
	if _rank == previous:
		return
	if _rank > previous:
		_hold_frames = config.rank_hold_frames
	best_rank = maxi(best_rank, _rank)
	rank_changed.emit(previous, _rank)
