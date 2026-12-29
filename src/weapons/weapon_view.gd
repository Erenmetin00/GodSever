class_name WeaponView extends Node3D
## Shows a weapon where the simulation says it is. Root of a weapon scene, placed anywhere below a CombatActor.
## The model points along -Z with the grip at the origin and the edges towards +X and -X.
##
## Reads only. It poses itself in the world instead of inheriting from `Visual`, because leaning or shaking the body
## must not move the blade away from the path that hits.
##
## Below an animated Kael the clips say where the weapon is between attacks. During attacks HitPathData does, always.

## Between actions, without an animated body. Close to the pose in which the attacks end, only heavier.
@export var carry_grip := Vector3(0.32, 0.9, -0.28)
@export var carry_direction := Vector3(0.58, -0.34, -0.74)
## Authored frames from wherever the weapon is into an attack. Always over before the first active frame.
@export var blend_in_frames: float = 6.0
## Frames from the end of an action into the carry pose.
@export var blend_out_frames: float = 16.0
@export var trail: WeaponTrail

## How fast the edge turns into the cut: share per metre the tip moves.
const EDGE_FOLLOW_PER_M: float = 1.5
## How fast the edge turns to the one of the clips between attacks, share per frame.
const EDGE_CARRY_PER_FRAME: float = 0.15
## A lift slower than this does not turn the edge, metres per frame.
const EDGE_MIN_SPEED: float = 0.1

var _actor: CombatActor
var _body: KaelView
var _body_cuts: int = 0
var _action: ActionData
var _frame: float = 0.0
var _blend_from: float = 0.0
var _idle_frames: float = 0.0
var _grip: Vector3
var _direction: Vector3
var _edge: Vector3 = Vector3.UP
var _from_grip: Vector3
var _from_direction: Vector3


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_actor = _find_actor()
	_body = _find_body()
	if _body != null:
		_body.hold(self)
	_grip = carry_grip
	_direction = carry_direction.normalized()
	_from_grip = _grip
	_from_direction = _direction
	_idle_frames = blend_out_frames


func _process(delta: float) -> void:
	if _actor == null or _actor.runner == null:
		return
	var action: ActionData = _shown_action()
	var frame: float = next_frame(_actor, _frame if action == _action else 0.0) if action != null else 0.0
	if action != _action or frame < _frame:
		_begin_blend(action, frame)
	var step: float = frame - _frame if action != null else 0.0
	_frame = frame
	if action != null:
		_pose_action(step)
	elif is_instance_valid(_body):
		_carry_by_clip()
	else:
		_idle_frames += delta * CombatClock.FRAMES_PER_SECOND
		_blend_to(carry_grip, carry_direction.normalized(), smoothstep(0.0, blend_out_frames, _idle_frames))
	var body: Transform3D = _actor.get_global_transform_interpolated()
	global_transform = body * _model_pose()
	if trail != null:
		trail.follow(action, frame, body, delta, _is_falling(action, step))


## Elapsed frames of the running action at this moment between two ticks.
static func displayed_frame(actor: CombatActor) -> float:
	var runner: ActionRunner = actor.runner
	# In hitstop nothing advances, and interpolating would replay the last tick again and again.
	if actor.local_frames <= 0.0:
		return runner.elapsed
	return lerpf(runner.previous_elapsed, runner.elapsed, Engine.get_physics_interpolation_fraction())


## The same without steps back. A plunge plays its last frame before the landing again in every tick of the fall.
static func next_frame(actor: CombatActor, last: float) -> float:
	var frame: float = displayed_frame(actor)
	return last if frame < last and actor.runner.elapsed >= last else frame


## Grip and unit direction as shown, in the actor's space.
func shown_grip() -> Vector3:
	return _grip


func shown_direction() -> Vector3:
	return _direction


func _find_actor() -> CombatActor:
	var node: Node = get_parent()
	while node != null and node is not CombatActor:
		node = node.get_parent()
	return node as CombatActor


func _find_body() -> KaelView:
	if get_parent() == null:
		return null
	for sibling: Node in get_parent().get_children():
		if sibling is KaelView:
			return sibling as KaelView
	return null


## A plunge shows its last frame before the landing until the ground comes. The blade still moves through the air.
func _is_falling(action: ActionData, step: float) -> bool:
	return action != null and _actor.runner.is_waiting_for_ground() and step <= 0.0 and _actor.local_frames > 0.0


func _shown_action() -> ActionData:
	var action: ActionData = _actor.runner.action
	return action if action != null and action.path != null else null


func _begin_blend(action: ActionData, frame: float) -> void:
	_action = action
	_frame = frame
	_blend_from = frame
	_idle_frames = 0.0
	_from_grip = _grip
	_from_direction = _direction


func _pose_action(step: float) -> void:
	var path: HitPathData = _action.path
	# A Riposte starts in the middle of the startup, so only what is left of it can be used.
	var length: float = minf(blend_in_frames, (_action.startup_frames - _blend_from) * 0.5)
	var weight: float = 1.0 if length <= 0.0 else smoothstep(0.0, length, _frame - _blend_from)
	_blend_to(path.grip_at(_frame), path.direction_at(_frame), weight)
	_turn_edge(path, step)


func _carry_by_clip() -> void:
	if _body.cuts != _body_cuts:
		_body_cuts = _body.cuts
		_begin_blend(null, 0.0)
	_idle_frames += _body.shown_step
	var held: Transform3D = _body.carried_weapon()
	var length: float = _body.cut_frames
	_blend_to(held.origin, held.basis.y.normalized(), 1.0 if length <= 0.0 else smoothstep(0.0, length, _idle_frames))
	var edge: Vector3 = held.basis.x if held.basis.x.dot(_edge) >= 0.0 else -held.basis.x
	_edge = _edge.lerp(edge, 1.0 - exp(-_body.shown_step * EDGE_CARRY_PER_FRAME))


func _blend_to(grip: Vector3, direction: Vector3, weight: float) -> void:
	_grip = _from_grip.lerp(grip, weight)
	if weight >= 1.0:
		_direction = direction
		return
	var from: Vector3 = _from_direction
	# Opposite directions have no shortest arc; lift the blade over the top.
	if from.dot(direction) < -0.999:
		from = (from + Vector3.UP * 0.1).normalized()
	_direction = from.slerp(direction, weight).normalized()


## A sword cuts with its edge. Both edges are equal, so the nearer one is used and nothing flips.
func _turn_edge(path: HitPathData, step: float) -> void:
	var movement: Vector3 = path.tip_at(_frame + 0.5) - path.tip_at(_frame - 0.5)
	movement -= _direction * movement.dot(_direction)
	var speed: float = movement.length()
	if speed < EDGE_MIN_SPEED or step <= 0.0:
		return
	var wanted: Vector3 = movement / speed
	if wanted.dot(_edge) < 0.0:
		wanted = -wanted
	_edge = _edge.lerp(wanted, 1.0 - exp(-speed * step * EDGE_FOLLOW_PER_M))


func _model_pose() -> Transform3D:
	var side: Vector3 = _edge - _direction * _edge.dot(_direction)
	if side.length_squared() < 0.0001:
		side = _direction.cross(Vector3.UP if absf(_direction.y) < 0.9 else Vector3.RIGHT)
	_edge = side.normalized()
	var back: Vector3 = -_direction
	return Transform3D(Basis(_edge, back.cross(_edge), back), _grip)
