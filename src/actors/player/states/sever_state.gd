class_name SeverState extends PlayerState
## Execution of a Broken enemy (Combat Design 9; plan, I-29). Kael and the victim are out of reach of everybody else.
## The victim is told exactly once how it ends, whatever happens to either of them.

## The lock points at the victim's target point; this absorbs that it need not stand exactly above its feet.
const LOCK_TOLERANCE := deg_to_rad(10.0)

var _victim: CombatActor
## The victim still waits for its end.
var _is_open: bool = false
var _is_completed: bool = false
var _elapsed: float = 0.0


func id() -> StringName:
	return Player.STATE_SEVER


## The locked enemy if it can be severed from here, otherwise the best mix of near and straight ahead. Null if none.
static func find_victim(kael: Player, lock_direction: Vector3) -> CombatActor:
	if kael.context == null:
		return null
	var config: PlayerCombatConfig = kael.combat_config
	var best: CombatActor = null
	var best_score: float = INF
	for enemy: CombatActor in kael.context.opponents_of(kael):
		var gap: Vector3 = enemy.global_position - kael.global_position
		var way: Vector3 = Motor.horizontal_of(gap)
		if not enemy.can_be_severed() or absf(gap.y) > config.sever_height_m or way.length() > config.sever_range_m:
			continue
		var angle: float = 0.0 if way.is_zero_approx() else way.angle_to(-kael.global_basis.z)
		if angle > deg_to_rad(config.sever_angle_deg):
			continue
		var score: float = way.length() / config.sever_range_m + angle / deg_to_rad(config.sever_angle_deg)
		if not lock_direction.is_zero_approx() and way.angle_to(lock_direction) <= LOCK_TOLERANCE:
			# Both shares are at most 1, so every locked one comes before every other.
			score -= 2.0
		if score < best_score:
			best = enemy
			best_score = score
	return best


func prepare(victim: CombatActor) -> void:
	_victim = victim


func enter(_intent: PlayerIntent) -> void:
	_elapsed = 0.0
	_is_completed = false
	player.motor.stop()
	player.defense.set_invulnerable(true)
	_victim.begin_sever(player)
	_is_open = _is_held()
	player.sever_started.emit(_victim)


## Leaving after the skip frame counts as carried through.
func exit(_intent: PlayerIntent) -> void:
	if _is_open and _can_skip() and _has_victim():
		_complete()
	abort()
	player.defense.set_invulnerable(false)
	player.sever_ended.emit(_is_completed)


## Lets the victim go if it still lives. Also called when Kael himself disappears.
func abort() -> void:
	if not _is_open:
		return
	_is_open = false
	if _is_held():
		_victim.end_sever(player, false)


func decide() -> void:
	if _is_open and not _has_victim():
		abort()


func is_finished() -> bool:
	var is_lost: bool = not _is_open and not _is_completed
	return is_lost or _elapsed >= player.combat_config.sever_frames - ActionRunner.EPSILON


func can_jump() -> bool:
	return _can_skip() and super()


func can_dash() -> bool:
	return _can_skip() and super()


func can_guard() -> bool:
	return _can_skip() and super()


func can_attack() -> bool:
	return _can_skip()


func can_sever() -> bool:
	return false


## 1-based frame that was played last.
func frame() -> int:
	return maxi(ceili(_elapsed - ActionRunner.EPSILON), 1)


func move(_intent: PlayerIntent, frames: float) -> void:
	var offset := Vector3.ZERO
	if _is_open and _has_victim():
		offset = _approach(frames)
	player.motor.carry(player.motor.stop_at_ledge(offset, player.combat_config.ledge_margin_m), frames)
	_elapsed += frames
	if _is_open and _has_victim() and _elapsed >= player.combat_config.sever_kill_frame - ActionRunner.EPSILON:
		var victim: CombatActor = _victim
		_complete()
		var hitstop: float = player.combat_config.sever_hitstop_frames * player.context.hitstop_scale
		player.clock.add_hitstop(hitstop)
		if is_instance_valid(victim):
			victim.clock.add_hitstop(hitstop)


func _can_skip() -> bool:
	return _elapsed >= player.combat_config.sever_skip_frames - ActionRunner.EPSILON


## False as soon as the victim refused, was released, has left the arena or was freed.
func _has_victim() -> bool:
	return player.context != null and _is_held() and _victim.context == player.context


func _is_held() -> bool:
	# By name until CombatActor declares it.
	return is_instance_valid(_victim) and _victim.is_inside_tree() and _victim.call(&"is_severed_by", player)


func _complete() -> void:
	_is_open = false
	_is_completed = true
	_victim.end_sever(player, true)
	player.context.severed.emit(player, _victim)


## Closes the distance at the start, so that the blade reaches the victim from everywhere in range.
func _approach(frames: float) -> Vector3:
	var way: Vector3 = Motor.horizontal_of(_victim.global_position - player.global_position)
	player.motor.face(way, frames)
	var left: float = player.combat_config.sever_approach_frames - _elapsed
	var missing: float = way.length() - player.combat_config.sever_distance_m
	if left <= ActionRunner.EPSILON or missing <= 0.0:
		return Vector3.ZERO
	return way.normalized() * missing * minf(frames / left, 1.0)
