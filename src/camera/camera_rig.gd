class_name CameraRig extends Node3D
## Orbit camera. The rig itself sits at the pivot and carries the view rotation, the Camera3D is
## moved straight back from it. Runs in _process on the interpolated target transform.

## After everything else that moves in _process, so that the camera never lags one frame behind.
const UPDATE_PRIORITY: int = 100
## Below Kael, how far the ground is looked for in air combat.
const GROUND_REACH_M: float = 20.0
const GROUND_MASK: int = 1
## Beyond the vertical the picture would flip.
const MAX_KICKED_PITCH: float = 1.55

@export var config: CameraConfig
## Its origin must be at the feet.
@export var target: Node3D
@export var targeting: TargetingService

## Callable(delta: float) -> Vector2, see PlayerInput.consume_look().
var look_provider: Callable

## Callable() -> bool: is Kael attacking in the air? From the first true until he lands, the camera widens so that
## his shadow stays visible. Without it, it never does.
var air_combat_provider: Callable
## Framed view for Sever: shot.start(attacker, victim), shot.stop(), shot.motion for reduced camera motion.
var shot: FramedShot

## What the player steers, x = yaw, y = pitch, in radians. The picture adds shoulder and shot, see _picture().
var _view: Vector2 = Vector2.ZERO
var _distance: float = 0.0
## Distance without obstacles; changes smoothly between normal and boss.
var _open_distance: float = 0.0
var _fov_deg: float = 0.0
var _is_placed: bool = false
## Smoothed height of the target's feet.
var _feet_height: float = 0.0
var _framing: LockFraming
var _framed_target: TargetPoint
var _is_framing: bool = false
var _shoulder: ShoulderFraming
var _aerial: AerialFraming
var _collision: CameraCollision
var _impulse: CameraImpulse

@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	# A moving parent or the engine's interpolation would be applied on top of our own motion.
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = UPDATE_PRIORITY
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_framing = LockFraming.new(config)
	var aspect: float = maxf(get_viewport().get_visible_rect().size.aspect(), TargetScoring.REFERENCE_ASPECT)
	_collision = CameraCollision.new(config,
			CameraCollision.near_plane_reach(_camera.near, config.max_fov_deg, aspect))
	_impulse = CameraImpulse.new(config)
	_shoulder = ShoulderFraming.new(config)
	_aerial = AerialFraming.new(config)
	shot = FramedShot.new(config)
	set_fov(config.fov_deg)
	if targeting != null and targeting.config == null:
		targeting.config = config


func _process(delta: float) -> void:
	update_rig(delta)


## One rendered frame. Public so that tests can run it without waiting.
func update_rig(delta: float) -> void:
	if not _has_target():
		return
	if not _is_placed:
		snap()
	var look := Vector2.ZERO
	if look_provider.is_valid():
		look = look_provider.call(delta)
	_place_pivot(LockFraming.damp(config.height_smoothing_rate, delta))
	# The mouse must not turn a view nobody sees.
	_turn(Vector2.ZERO if shot.is_running() else look, delta)
	_open_distance = lerpf(_open_distance, _ideal_distance(), LockFraming.damp(config.lock_turn_speed, delta))
	_widen_in_air_combat(delta)
	shot.advance(_space(), _collision, global_position, _picture().x, delta)
	if shot.weight() > 0.0:
		global_position = _collision.slide(_space(), global_position, shot.focus(), shot.weight())
	_impulse.advance(delta)
	_move_camera(delta)
	if is_instance_valid(targeting):
		targeting.view_direction = view_forward()


## Direction of "forward" for the player. With a lock this is the line to the target plus the manual offset; the
## picture may be turned further, see view_forward().
func view_yaw() -> float:
	return _view.x


func view_pitch() -> float:
	return _view.y


## Where the picture looks, without kicks.
func view_forward() -> Vector3:
	return -_view_basis().z


## Position of the camera, not of the pivot: targeting judges what is on screen.
func view_origin() -> Vector3:
	return _camera.global_position


func pivot_position() -> Vector3:
	return global_position


## Below config.min_distance_m the player model fills the view and should be hidden.
func camera_distance() -> float:
	return _distance


## Turns the view at once, for spawns and tests.
func set_view(yaw: float, pitch: float) -> void:
	_view = Vector2(wrapf(yaw, -PI, PI), _limit_pitch(pitch))


## Vertical field of view, kept within the limits of the config.
func set_fov(fov_deg: float) -> void:
	_fov_deg = clampf(fov_deg, config.min_fov_deg, config.max_fov_deg)
	_apply_impulse()


## Short rotation of the picture only, x = degrees up, y = degrees to the right. Aim and movement keep the calm view.
func add_kick(kick_deg: Vector2) -> void:
	_impulse.add_kick(kick_deg)


## Takes `share` of the field of view away for `frames`, in real time.
func add_zoom(share: float, frames: float) -> void:
	_impulse.add_zoom(share, frames)


## Jumps to the ideal position without smoothing, after teleports.
func snap() -> void:
	if not _has_target():
		return
	_is_placed = true
	_impulse.reset()
	_aerial.reset()
	shot.reset()
	_place_pivot(1.0)
	var locked: TargetPoint = _locked_target()
	if locked != null:
		var goal: Vector2 = _framing.goal_view(_view, locked.global_position - global_position, _fov_deg)
		set_view(goal.x, goal.y)
	_open_distance = _ideal_distance()
	_shoulder.snap(_shoulder_goal(locked) if locked != null else 0.0)
	var free: float = _free_distance()
	_apply(_collision.anticipated_distance(_space(), global_position, _view_basis().z, free))


func _has_target() -> bool:
	return is_instance_valid(target) and target.is_inside_tree()


func _locked_target() -> TargetPoint:
	var locked: TargetPoint = targeting.locked_target() if is_instance_valid(targeting) else null
	if locked != _framed_target:
		_framed_target = locked
		_framing.reset()
		if locked != null and targeting.is_handover():
			_framing.begin_turn(_view)
		elif locked != null and not _is_framing:
			var line: float = _framing.goal_view(_view, locked.global_position - global_position, _fov_deg).x
			_shoulder.begin(angle_difference(line, _view.x + _shoulder.yaw()))
	_is_framing = locked != null
	return locked


func _shoulder_goal(locked: TargetPoint) -> float:
	var offset: Vector3 = locked.global_position - global_position
	return _shoulder.goal(_open_distance * cos(_view.y), Vector2(offset.x, offset.z).length())


## Only asked when the camera is pushed in, because it costs two sweeps.
func _is_other_side_freer(shoulder_goal: float) -> bool:
	if _distance > _open_distance - config.shoulder_side_gain_m:
		return false
	var free: Array[float] = []
	for yaw: float in [shoulder_goal, -shoulder_goal]:
		var back: Vector3 = Basis.from_euler(Vector3(_view.y, _view.x + yaw, 0.0)).z
		free.append(_collision.free_distance(_space(), global_position, back, _open_distance))
	return free[1] > free[0] + config.shoulder_side_gain_m


func _widen_in_air_combat(delta: float) -> void:
	var is_fighting: bool = air_combat_provider.is_valid() and air_combat_provider.call()
	var height: float = _height_above_ground() if _aerial.needs_height(is_fighting) else 0.0
	var before: float = _aerial.extra_distance()
	_aerial.advance(is_fighting, height, _view.y, _fov_deg, _open_distance, delta)
	# Smooth by itself. The speed limit for the way back from a wall would only make the shadow late.
	_distance += maxf(_aerial.extra_distance() - before, 0.0)


func _height_above_ground() -> float:
	var feet: Vector3 = target.get_global_transform_interpolated().origin
	# Starts a little higher, otherwise standing on the ground would count as below it.
	var from: Vector3 = feet + Vector3.UP * config.height_smoothing_limit_m
	var query := PhysicsRayQueryParameters3D.create(from, feet + Vector3.DOWN * GROUND_REACH_M, GROUND_MASK)
	var hit: Dictionary = _space().intersect_ray(query)
	return GROUND_REACH_M if hit.is_empty() else maxf(feet.y - (hit["position"] as Vector3).y, 0.0)


## follow: share of the height difference made up now, 1 = all of it.
func _place_pivot(follow: float) -> void:
	var feet: Vector3 = target.get_global_transform_interpolated().origin
	var limit: float = config.height_smoothing_limit_m
	_feet_height = clampf(lerpf(_feet_height, feet.y, follow), feet.y - limit, feet.y + limit)
	feet.y = _feet_height
	global_position = _collision.solve_pivot(_space(), feet)


func _turn(look: Vector2, delta: float) -> void:
	# Looking right means turning clockwise, which is a negative rotation around the up axis.
	var turn := Vector2(-look.x, look.y)
	var next: Vector2 = _view + turn
	var locked: TargetPoint = _locked_target()
	if locked != null:
		next = _framing.advance(_view, locked.global_position - global_position, turn, _fov_deg, delta)
		var shoulder_goal: float = _shoulder_goal(locked)
		_shoulder.advance(shoulder_goal, _framing.manual_offset().x, _is_other_side_freer(shoulder_goal), delta)
	else:
		next.x += _shoulder.hand_over(delta)
	set_view(next.x, next.y)


func _move_camera(delta: float) -> void:
	var free: float = _free_distance()
	var wanted: float = _collision.anticipated_distance(_space(), global_position, _view_basis().z, free)
	var next: float = move_toward(_distance, wanted, config.return_speed_mps * delta)
	if _distance > wanted:
		next = lerpf(_distance, wanted, LockFraming.damp(config.anticipation_rate, delta))
	# Obstacles in the way win over every smoothing.
	_apply(minf(next, free))


func _apply(distance: float) -> void:
	_distance = distance
	global_basis = _view_basis()
	_camera.transform = Transform3D(Basis.IDENTITY, Vector3.BACK * distance)
	_apply_impulse()


## The camera only turns on the spot: the place was checked with a sphere around the near plane at the widest
## field of view, so no kick and no zoom can bring geometry into view.
func _apply_impulse() -> void:
	_camera.fov = _fov_deg * (1.0 - _impulse.zoom())
	var kick: Vector2 = _impulse.kick()
	if kick == Vector2.ZERO:
		_camera.basis = Basis.IDENTITY
		return
	var picture: Vector2 = _picture()
	var pitch: float = clampf(picture.y + deg_to_rad(kick.x), -MAX_KICKED_PITCH, MAX_KICKED_PITCH)
	# Built from yaw and pitch, because turning the camera around its own axes would add roll.
	_camera.basis = _view_basis().inverse() * Basis.from_euler(Vector3(pitch, picture.x - deg_to_rad(kick.y), 0.0))


func _free_distance() -> float:
	return _collision.free_distance(_space(), global_position, _view_basis().z, _wanted_distance())


## Distance without obstacles.
func _wanted_distance() -> float:
	return shot.mix_distance(_open_distance + _aerial.extra_distance())


func _ideal_distance() -> float:
	var locked: TargetPoint = _locked_target()
	return config.boss_distance_m if locked != null and locked.is_boss else config.distance_m


## View of the picture as (yaw, pitch).
func _picture() -> Vector2:
	return shot.mix_view(Vector2(_view.x + _shoulder.yaw(), _view.y))


func _view_basis() -> Basis:
	var picture: Vector2 = _picture()
	return Basis.from_euler(Vector3(picture.y, picture.x, 0.0))


func _limit_pitch(pitch: float) -> float:
	return clampf(pitch, deg_to_rad(config.min_pitch_deg), deg_to_rad(config.max_pitch_deg))


func _space() -> PhysicsDirectSpaceState3D:
	return get_world_3d().direct_space_state
