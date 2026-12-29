class_name MovementRoom extends Node3D
## Playable Phase 1 test room. The only place that knows player, input, camera and targeting at once.

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const CAMERA_SCENE: PackedScene = preload("res://scenes/camera/camera_rig.tscn")
const OVERLAY_PATH: String = "res://scenes/debug/debug_overlay.tscn"
const FALL_LIMIT_M: float = -15.0

var player: Player
var input: PlayerInput
var targeting: TargetingService
var camera_rig: CameraRig


func _ready() -> void:
	_create_actors()
	_wire()
	for node: Node in find_children("*", "TargetPoint"):
		targeting.register(node as TargetPoint)
	camera_rig.snap()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(_delta: float) -> void:
	targeting.tick(player.global_position, 1.0 / CombatClock.ticks_per_frame())
	if player.global_position.y < FALL_LIMIT_M:
		player.teleport(_spawn())
		camera_rig.snap()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _create_actors() -> void:
	InputBindings.install_defaults()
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
	targeting.config = camera_rig.config


func _wire() -> void:
	input.view_yaw_provider = camera_rig.view_yaw
	camera_rig.look_provider = input.consume_look
	input.lock_on_pressed.connect(func() -> void:
		targeting.toggle_lock(player.global_position, camera_rig.view_origin(), camera_rig.view_forward()))
	input.target_switch_requested.connect(func(side: int) -> void:
		targeting.switch_target(side, camera_rig.view_origin(), camera_rig.view_forward()))


func _spawn() -> Transform3D:
	return (get_node("Spawn") as Marker3D).transform
