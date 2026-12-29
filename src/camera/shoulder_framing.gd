class_name ShoulderFraming extends RefCounted
## While locked, the camera stands a little to one side of the line from the target through Kael, so that he does
## not hide the target (K-07). It is a turn around Kael on top of the view: Kael stays in the centre, nothing rolls,
## and "forward" on the stick still means straight towards the target, see CameraRig.view_yaw().

enum Side { LEFT = -1, RIGHT = 1 }

var _config: CameraConfig
## Positive = camera to the right of Kael.
var _side: int = Side.RIGHT
var _yaw := SpringValue.new()
var _blocked_frames: float = 0.0


func _init(config: CameraConfig) -> void:
	_config = config


func reset() -> void:
	_yaw.reset()
	_blocked_frames = 0.0


## Current turn in radians.
func yaw() -> float:
	return _yaw.value


## A new lock: stays on the side where the camera already is. `off_line`: turn of the picture away from the target line.
func begin(off_line: float) -> void:
	_blocked_frames = 0.0
	if absf(off_line) > deg_to_rad(_config.shoulder_side_threshold_deg):
		_side = Side.RIGHT if off_line > 0.0 else Side.LEFT


## Turn that uncovers the target. `kael` and `target` are horizontal distances: camera to Kael, Kael to target.
func goal(kael: float, target: float) -> float:
	var body: float = _config.shoulder_body_radius_m
	# Seen from the camera, both outlines just touch at this angle between them.
	var apart: float = atan(body / kael) + atan(body / (kael + target))
	var turn: float = PI * 0.5
	var ratio: float = kael * sin(apart)
	if ratio < target:
		turn = apart + asin(ratio / target)
	# Far targets stand above Kael in the picture anyway.
	var fade: float = 1.0 - smoothstep(_config.shoulder_fade_start_m, _config.shoulder_fade_end_m, target)
	return _side * minf(turn, deg_to_rad(_config.shoulder_max_deg)) * fade


## Share 0..1 of the turn that is worth its price: `here` is the free distance at the shoulder, `behind` the one
## exactly behind Kael. In a corridor a full turn would press the camera against the wall and close to his back.
func worth(here: float, behind: float) -> float:
	return smoothstep(_config.shoulder_room_none, _config.shoulder_room_full, here / maxf(behind, 0.01))


## manual_yaw: offset the player holds with the look input. Only that, or a wall for a while, changes the side.
func advance(goal_yaw: float, manual_yaw: float, is_other_side_freer: bool, delta: float) -> void:
	_blocked_frames = _blocked_frames + delta * CombatClock.FRAMES_PER_SECOND if is_other_side_freer else 0.0
	var is_pushed: bool = -manual_yaw * _side > deg_to_rad(_config.shoulder_push_deg)
	if is_pushed or _blocked_frames >= _config.shoulder_blocked_frames:
		_side = -_side
		_blocked_frames = 0.0
		goal_yaw = -goal_yaw
	_yaw.advance(goal_yaw, _config.shoulder_rate, delta)


func snap(goal_yaw: float) -> void:
	_yaw.reset(goal_yaw)


## After the lock: returns the part of the turn that the view takes over now. The picture stands still meanwhile.
func hand_over(delta: float) -> float:
	var rest: float = _yaw.value
	if absf(rest) < SpringValue.REST:
		_yaw.reset()
		return rest
	var part: float = rest * LockFraming.damp(_config.shoulder_rate, delta)
	_yaw.reset(rest - part)
	return part
