class_name MovementRoom extends Node3D
## Playable Phase 1 test room. The only place that knows player, input, camera and targeting at once.

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const CAMERA_SCENE: PackedScene = preload("res://scenes/camera/camera_rig.tscn")
const OVERLAY_PATH: String = "res://scenes/debug/debug_overlay.tscn"
const FALL_LIMIT_M: float = -15.0
const START_PITCH_DEG: float = -12.0

var player: Player
var input: PlayerInput
var targeting: TargetingService
var camera_rig: CameraRig


func _ready() -> void:
	_create_actors()
	_wire()
	_add_debug_overlay()
	camera_rig.set_view(player.global_rotation.y, deg_to_rad(START_PITCH_DEG))
	camera_rig.snap()
	# A benchmark must not take the mouse away from whoever sits at the machine.
	_capture_mouse(not OS.has_feature("bench"))


func _process(_delta: float) -> void:
	# In tight corners the camera ends up inside the model.
	var visual: Node3D = player.get_node_or_null("Visual") as Node3D
	if visual != null:
		visual.visible = camera_rig.camera_distance() >= camera_rig.config.min_distance_m


func _physics_process(_delta: float) -> void:
	targeting.tick(player.global_position, CombatClock.frames_per_tick())
	if player.global_position.y < FALL_LIMIT_M:
		player.teleport(_spawn())
		camera_rig.snap()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_capture_mouse(false)
	elif event is InputEventMouseButton and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		_capture_mouse(true)


func _capture_mouse(captured: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE
	input.mouse_look_enabled = captured


func _create_actors() -> void:
	input = PlayerInput.new()
	targeting = TargetingService.new()
	add_child(input)
	add_child(targeting)
	player = PLAYER_SCENE.instantiate() as Player
	player.intent_source = input
	player.transform = _spawn()
	add_child(player)
	camera_rig = CAMERA_SCENE.instantiate() as CameraRig
	camera_rig.target = player
	camera_rig.targeting = targeting
	add_child(camera_rig)
	input.mouse_sensitivity = camera_rig.config.mouse_sensitivity
	input.stick_speed_deg = camera_rig.config.stick_speed_deg


func _wire() -> void:
	input.view_yaw_provider = camera_rig.view_yaw
	input.reference_direction_provider = _reference_direction
	input.screen_yaw_provider = func() -> float:
		var forward: Vector3 = camera_rig.view_forward()
		return atan2(-forward.x, -forward.z)
	input.aim_direction_provider = func(move_world: Vector3) -> Vector3:
		return targeting.aim_direction(player.global_position, -player.global_basis.z, move_world,
				camera_rig.view_origin(), camera_rig.view_forward())
	camera_rig.air_combat_provider = func() -> bool:
		return player.current_state() == Player.STATE_ATTACK and not player.motor.grounded
	camera_rig.look_provider = input.consume_look
	input.lock_on_pressed.connect(func() -> void:
		targeting.toggle_lock(player.global_position, camera_rig.view_origin(), camera_rig.view_forward()))
	input.target_switch_requested.connect(func(side: int) -> void:
		targeting.switch_target(side, camera_rig.view_origin(), camera_rig.view_forward()))


func _add_debug_overlay() -> void:
	if not OS.is_debug_build():
		return
	var overlay: DebugOverlay = (load(OVERLAY_PATH) as PackedScene).instantiate() as DebugOverlay
	overlay.player = player
	overlay.targeting = targeting
	add_child(overlay)


## Toward and Back mean the locked target, otherwise Kael's facing.
func _reference_direction() -> Vector3:
	var locked: TargetPoint = targeting.locked_target()
	if locked != null:
		return locked.global_position - player.global_position
	return -player.global_basis.z


func _spawn() -> Transform3D:
	return (get_node("Spawn") as Marker3D).transform
