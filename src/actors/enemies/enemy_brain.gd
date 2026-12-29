class_name EnemyBrain extends RefCounted
## Decides what an enemy wants to do. Knows no nodes and moves nothing, so it can be tested alone.

enum Want { HOLD, RETURN_HOME, APPROACH, CIRCLE, ATTACK }

const HOME_TOLERANCE_M: float = 0.05

## Direction of circling, seen from above.
var circle_side: float = 1.0

var _config: EnemyConfig
var _next: EnemyAttackData
var _cycle_index: int = 0
var _pause_left: float = 0.0
var _calm_frames: float = 0.0
var _is_engaged: bool = false
## Until the direction of circling is chosen anew while waiting for a turn.
var _side_left: float = 0.0


func _init(config: EnemyConfig) -> void:
	_config = config


func reset() -> void:
	_next = null
	_cycle_index = 0
	_pause_left = 0.0
	_calm_frames = 0.0
	_is_engaged = false
	_side_left = 0.0


## The attack that ATTACK refers to.
func next_attack() -> EnemyAttackData:
	return _next


## The pause is over; only distance, facing and the others decide now.
func is_ready() -> bool:
	return _is_engaged and _pause_left <= 0.0


## Close enough to step forward when its turn comes.
func is_near(distance_m: float) -> bool:
	return _config.is_stationary or distance_m <= _config.preferred_distance_m + _config.distance_band_m


## Only called while the enemy is free to act, so pauses do not run out during attacks and reactions.
func think(senses: EnemySenses, frames: float, random: RandomNumberGenerator) -> Want:
	_calm_frames += frames
	if _config.is_stationary and _wants_home(senses):
		return Want.RETURN_HOME
	if not _update_engagement(senses, random):
		return Want.HOLD
	if _pause_left > 0.0:
		_pause_left -= frames if is_near(senses.distance_m) else 0.0
		return _wait(senses)
	_fit_attack(senses)
	var is_aimed: bool = _next.is_in_range(senses.distance_m) and senses.angle_deg <= _config.attack_angle_deg
	if is_aimed and senses.may_attack:
		return Want.ATTACK
	if not senses.has_turn:
		if is_near(senses.distance_m):
			_choose_side(senses, frames, random)
		return _wait(senses)
	if _config.is_stationary or senses.distance_m <= _next.max_range_m:
		# Close enough, but still turning, or fixed to its place.
		return Want.HOLD
	return Want.APPROACH


func attack_started(random: RandomNumberGenerator) -> void:
	_cycle_index += 1
	_prepare(random)


## After a hit the enemy collects itself before it attacks again. The pause is not restarted, or a player who
## never stops attacking would never be attacked.
func disturbed() -> void:
	_calm_frames = 0.0
	if _is_engaged:
		_pause_left = maxf(_pause_left, _config.pause_after_hit_frames)


func _wants_home(senses: EnemySenses) -> bool:
	return _calm_frames >= _config.return_after_frames and senses.distance_to_home_m > HOME_TOLERANCE_M


func _update_engagement(senses: EnemySenses, random: RandomNumberGenerator) -> bool:
	if not senses.has_target or _config.attacks.is_empty():
		_is_engaged = false
		return false
	if _is_engaged:
		_is_engaged = senses.distance_m <= _config.lose_range_m
	elif senses.distance_m <= _config.aggro_range_m:
		_is_engaged = true
		_prepare(random)
	return _is_engaged


## Keeps its distance and stays in motion.
func _wait(senses: EnemySenses) -> Want:
	if not is_near(senses.distance_m):
		return Want.APPROACH
	return Want.HOLD if _config.is_stationary else Want.CIRCLE


## Waiting for a turn: changes direction now and then, or walks into view.
func _choose_side(senses: EnemySenses, frames: float, random: RandomNumberGenerator) -> void:
	_side_left -= frames
	if senses.side_to_view != 0.0:
		circle_side = senses.side_to_view
	elif _side_left <= 0.0:
		_side_left = random.randf_range(_config.pause_min_frames, _config.pause_max_frames)
		circle_side = 1.0 if random.randf() < 0.5 else -1.0


## Answers a retreat, and does not insist on an attack the target is too close for.
func _fit_attack(senses: EnemySenses) -> void:
	var is_retreating: bool = _config.retreat_mps > 0.0 and senses.retreat_mps >= _config.retreat_mps
	for attack: EnemyAttackData in _config.attacks:
		if not attack.is_in_range(senses.distance_m):
			continue
		if (is_retreating and attack.answers_retreat) or senses.distance_m < _next.min_range_m:
			_next = attack
			return


func _prepare(random: RandomNumberGenerator) -> void:
	_next = _pick(random)
	_start_pause(random)


func _start_pause(random: RandomNumberGenerator) -> void:
	_pause_left = random.randf_range(_config.pause_min_frames, _config.pause_max_frames)
	circle_side = 1.0 if random.randf() < 0.5 else -1.0


func _pick(random: RandomNumberGenerator) -> EnemyAttackData:
	if _config.selection == EnemyConfig.Selection.CYCLE:
		return _config.attacks[_cycle_index % _config.attacks.size()]
	var total: float = 0.0
	for attack: EnemyAttackData in _config.attacks:
		total += attack.weight
	var roll: float = random.randf() * total
	for attack: EnemyAttackData in _config.attacks:
		roll -= attack.weight
		if roll < 0.0:
			return attack
	return _config.attacks[-1]
