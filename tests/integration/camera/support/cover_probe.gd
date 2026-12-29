class_name CoverProbe extends Node3D
## Two capsules with the size of the G0 bodies: Kael and his target. Measures on a grid of view rays how much of the
## target's outline Kael hides from the camera. Weapons are not part of it.

const KAEL_LAYER: int = 1 << 20
const TARGET_LAYER: int = 1 << 21
const RADIUS: float = 0.35
const KAEL_HEIGHT: float = 1.85
const TARGET_HEIGHT: float = 1.8
const COLUMNS: int = 21
const ROWS: int = 45

var kael: StaticBody3D
var foe: StaticBody3D


func _init() -> void:
	kael = _body(KAEL_LAYER, KAEL_HEIGHT)
	foe = _body(TARGET_LAYER, TARGET_HEIGHT)


## Places both and gives the physics server the new positions at once.
func place(kael_feet: Vector3, target_feet: Vector3) -> void:
	kael.position = kael_feet
	foe.position = target_feet
	for body: StaticBody3D in [kael, foe]:
		body.force_update_transform()
		PhysicsServer3D.body_set_state(body.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, body.global_transform)


## 0 = the target is fully visible, 1 = fully hidden behind Kael.
func covered_share(eye: Vector3) -> float:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var towards: Vector3 = foe.global_position - eye
	towards.y = 0.0
	var right: Vector3 = towards.normalized().cross(Vector3.UP)
	var seen: int = 0
	var hidden: int = 0
	for column: int in COLUMNS:
		for row: int in ROWS:
			var across: float = lerpf(-RADIUS, RADIUS, (column + 0.5) / COLUMNS)
			var point: Vector3 = foe.global_position + right * across + Vector3.UP * TARGET_HEIGHT * (row + 0.5) / ROWS
			var beyond: Vector3 = eye + (point - eye) * 1.5
			if not _hits(space, eye, beyond, TARGET_LAYER):
				continue
			seen += 1
			hidden += int(_hits(space, eye, beyond, KAEL_LAYER))
	return float(hidden) / seen if seen > 0 else 0.0


func _hits(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, mask: int) -> bool:
	return not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask)).is_empty()


func _body(layer: int, height: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = height
	collision.shape = capsule
	collision.position.y = height * 0.5
	body.add_child(collision)
	add_child(body)
	return body
