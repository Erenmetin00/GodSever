class_name AttackTokens extends RefCounted
## Limits how many enemies attack at once and keeps attacks on the screen (Combat Design 7.5, rule 6).
## The view comes from Kael's intent, never from the camera node, so recordings repeat it.
##
## acquire() and release() are the rule. The queue behind has_turn() only decides who steps forward next, so that
## the others keep circling and nobody waits forever. It never blocks an enemy that already stands in reach.

const CAMERA: CameraConfig = preload("res://data/camera/camera_config.tres")
const ASPECT: float = 16.0 / 9.0

## Guardian; Pilgrim 1, Heretic 3 (Combat Design 13).
var limit: int = 2

var _holders: Array[CombatActor] = []
## Longest waiting first.
var _queue: Array[CombatActor] = []


## True if `actor` may attack now. Asking again while holding a token is allowed.
func acquire(actor: CombatActor) -> bool:
	if not has_room(actor):
		return false
	_queue.erase(actor)
	if actor not in _holders:
		_holders.append(actor)
	return true


## Gives back the token and the place in the queue.
func release(actor: CombatActor) -> void:
	_holders.erase(actor)
	_queue.erase(actor)


func count() -> int:
	_drop_the_gone()
	return _holders.size()


func holds(actor: CombatActor) -> bool:
	return actor in _holders


## Whether acquire() would succeed.
func has_room(actor: CombatActor) -> bool:
	_drop_the_gone()
	return actor in _holders or _holders.size() < limit


## Queues `actor` up. True when it is among the next ones that will find a free token.
func has_turn(actor: CombatActor) -> bool:
	_drop_the_gone()
	if actor in _holders:
		return true
	if actor not in _queue:
		_queue.append(actor)
	return _queue.find(actor) < limit - _holders.size()


## Whether `place` lies in the horizontal view cone of a camera behind Kael (plan, I-30).
static func is_in_view(place: Vector3, player_place: Vector3, view_yaw: float) -> bool:
	var forward: Vector3 = view_direction(view_yaw)
	var from_camera: Vector3 = place - (player_place - forward * CAMERA.distance_m)
	from_camera.y = 0.0
	return forward.angle_to(from_camera) <= half_view_angle() if not from_camera.is_zero_approx() else true


## fov_deg is vertical, as in Camera3D.
static func half_view_angle() -> float:
	return atan(tan(deg_to_rad(CAMERA.fov_deg) * 0.5) * ASPECT)


static func view_direction(view_yaw: float) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, view_yaw)


func _drop_the_gone() -> void:
	_holders.assign(_holders.filter(_is_here))
	_queue.assign(_queue.filter(_is_here))


func _is_here(actor: Variant) -> bool:
	return is_instance_valid(actor) and not actor.is_dead()
