class_name EnemySenses extends RefCounted
## What an enemy may know when it decides: only what a spectator could see.

## Method of the player: yaw of the view in his intent, radians (plan, I-30).
const VIEW_YAW := &"view_yaw"

var has_target: bool = false
var distance_m: float = INF
## Between the own facing and the target, 0..180.
var angle_deg: float = 0.0
var distance_to_home_m: float = 0.0
## Speed at which the target moves straight away.
var retreat_mps: float = 0.0
## An attack could start now: on the screen, and a token is free.
var may_attack: bool = true
## One of the next in line. The others wait at a distance.
var has_turn: bool = true
## Direction of circling that leads into Kael's view, 0 when already there.
var side_to_view: float = 0.0


## Actors that left the arena are never kept. Null if there is none.
static func nearest_opponent(enemy: Enemy) -> CombatActor:
	var nearest: CombatActor = null
	if enemy.context == null:
		return null
	for other: CombatActor in enemy.context.opponents_of(enemy):
		if nearest == null or (enemy.global_position.distance_squared_to(other.global_position)
				< enemy.global_position.distance_squared_to(nearest.global_position)):
			nearest = other
	return nearest


func observe(enemy: Enemy) -> void:
	has_target = enemy.target != null
	distance_to_home_m = enemy.to_home().length()
	if has_target:
		var offset: Vector3 = enemy.to_target()
		distance_m = offset.length()
		angle_deg = rad_to_deg((-enemy.global_basis.z).angle_to(offset)) if not offset.is_zero_approx() else 0.0
		retreat_mps = enemy.target.velocity.dot(offset.normalized())
	_look_for_a_turn(enemy)


## Whoever is not ready, off the screen or too far away leaves its place in the line to the others.
func _look_for_a_turn(enemy: Enemy) -> void:
	may_attack = false
	has_turn = false
	side_to_view = 0.0
	if enemy.context == null:
		return
	var tokens: AttackTokens = enemy.context.tokens
	if not has_target or not enemy.brain.is_ready():
		tokens.release(enemy)
		return
	_look_for_the_view(enemy)
	if side_to_view != 0.0 or not enemy.brain.is_near(distance_m):
		tokens.release(enemy)
	else:
		has_turn = tokens.has_turn(enemy)
	may_attack = side_to_view == 0.0 and tokens.has_room(enemy)


## Targets that do not say where they look see everything.
func _look_for_the_view(enemy: Enemy) -> void:
	if not enemy.target.has_method(VIEW_YAW):
		return
	var yaw: float = enemy.target.call(VIEW_YAW)
	if AttackTokens.is_in_view(enemy.global_position, enemy.target.global_position, yaw):
		return
	var sideways: Vector3 = enemy.to_target().normalized().cross(Vector3.UP)
	side_to_view = 1.0 if AttackTokens.view_direction(yaw).dot(sideways) >= 0.0 else -1.0
