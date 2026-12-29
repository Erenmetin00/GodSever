class_name EnemyAttackState extends EnemyState
## Runs the chosen action: follows the target early in the telegraph, then commits.

var _attack: EnemyAttackData
var _start_facing: Vector3


func id() -> StringName:
	return Enemy.STATE_ATTACK


func enter() -> void:
	_attack = enemy.brain.next_attack()
	_start_facing = -enemy.global_basis.z
	enemy.motor.stop()
	enemy.runner.request(_attack.action)
	enemy.brain.attack_started(enemy.context.random)


func is_finished() -> bool:
	return not enemy.runner.is_running()


func move(frames: float) -> void:
	var runner: ActionRunner = enemy.runner
	runner.advance(frames)
	_track(runner.previous_elapsed, runner.elapsed)
	var action: ActionData = runner.action
	var step: float = action.motion_at(runner.elapsed) - action.motion_at(runner.previous_elapsed)
	var offset: Vector3 = -enemy.global_basis.z * minf(step, _room_ahead())
	if _attack.ledge_margin_m > 0.0:
		offset = enemy.motor.stop_at_ledge(offset, _attack.ledge_margin_m)
	enemy.shift(offset, frames)


## Part of the telegraph in which a shield still covers the enemy.
func keeps_shield_up() -> bool:
	return enemy.runner.is_running() and enemy.runner.elapsed < _attack.shield_up_frames


## Only the part of the tick before the limit turns, so slows and tick rates change nothing.
func _track(from: float, to: float) -> void:
	var limit: float = _attack.action.startup_frames - _attack.tracking_stop_frames
	var frames: float = minf(to, limit) - from
	if frames <= 0.0 or enemy.target == null:
		return
	var direction: Vector3 = enemy.to_target().normalized()
	var angle: float = _start_facing.signed_angle_to(direction, Vector3.UP)
	var most: float = deg_to_rad(_attack.action.turn_limit_deg)
	enemy.motor.face(_start_facing.rotated(Vector3.UP, clampf(angle, -most, most)), frames)


## The step into the attack ends in front of the target instead of pushing it along.
func _room_ahead() -> float:
	if enemy.target == null:
		return INF
	var offset: Vector3 = enemy.to_target()
	var reach: float = enemy.body_radius_m + enemy.target.body_radius_m
	var ahead: float = offset.dot(-enemy.global_basis.z)
	var beside: float = sqrt(maxf(offset.length_squared() - ahead * ahead, 0.0))
	return INF if ahead <= 0.0 or beside > reach else maxf(ahead - reach - _attack.keep_gap_m, 0.0)
