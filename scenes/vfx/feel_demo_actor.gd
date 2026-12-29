extends CombatActor
## Stand-in for the feel demo: performs actions, freezes in hitstop, has no input, no AI and no real hits.

@warning_ignore_start("unused_signal")
signal landed
signal charge_level_reached(level: int)
signal sever_started(victim: CombatActor)
@warning_ignore_restore("unused_signal")

const WEAPON_SIZE := Vector3(0.09, 0.03, 1.0)

@export var body_color: Color = Color.GRAY

var _weapon: MeshInstance3D


func _ready() -> void:
	super()
	motor.grounded = true
	health.maximum = 100000.0
	health.refill()
	_weapon = $Visual/Weapon
	var material := StandardMaterial3D.new()
	material.albedo_color = body_color
	($Visual/Body as MeshInstance3D).material_override = material


func decide() -> void:
	runner.finish_if_complete()


func move() -> void:
	if local_frames > 0.0:
		runner.advance(local_frames)
	_show_weapon()


func _show_weapon() -> void:
	var grip := Vector3(0.35, 1.0, -0.25)
	var direction := Vector3(0.3, 0.75, 0.6).normalized()
	var length: float = 1.8
	if runner.is_running() and runner.action.path != null:
		var path: HitPathData = runner.action.path
		grip = path.grip_at(runner.elapsed)
		direction = path.direction_at(runner.elapsed)
		length = path.length_m
	var up: Vector3 = Vector3.RIGHT if absf(direction.y) > 0.95 else Vector3.UP
	var turn := Basis.looking_at(direction, up)
	_weapon.transform = Transform3D(turn.scaled_local(Vector3(1.0, 1.0, length)), grip + direction * length * 0.5)


func _react(_event: HitEvent) -> void:
	pass


func _die(_event: HitEvent) -> void:
	pass
