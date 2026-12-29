class_name EncounterCourse extends Node3D
## Several encounters at one place, one after the other. Entering the ring starts the next one; after the last one the
## first follows again. The children are the Encounter nodes.

signal encounter_completed(id: StringName)

const RING_COLOR := Color(0.85, 0.62, 0.25)

## Kael starts a fight by coming this close to the middle.
@export var trigger_radius_m: float = 5.0

var _encounters: Array[Encounter] = []
var _next: int = 0
## He has to leave the ring once before the next fight begins.
var _is_armed: bool = true
var _ring: MeshInstance3D


func _ready() -> void:
	for child: Node in get_children():
		if child is Encounter:
			_encounters.append(child)
	_ring = _make_ring()
	add_child(_ring)


func prepare(director: CombatDirector) -> void:
	for encounter: Encounter in _encounters:
		encounter.prepare(director)
		encounter.completed.connect(_on_completed.bind(encounter))


## Call once per physics tick with Kael's position.
func tick(place: Vector3) -> void:
	var is_inside: bool = Vector2(place.x - global_position.x, place.z - global_position.z).length() <= trigger_radius_m
	if is_running() or _encounters.is_empty():
		return
	_is_armed = _is_armed or not is_inside
	_ring.visible = _is_armed
	if _is_armed and is_inside:
		_is_armed = false
		_ring.visible = false
		_encounters[_next].reset()
		_encounters[_next].start()


func is_running() -> bool:
	return current() != null and current().phase() == Encounter.Phase.RUNNING


func current() -> Encounter:
	return _encounters[_next] if not _encounters.is_empty() else null


## After a defeat: the same encounter begins again.
func reset() -> void:
	for encounter: Encounter in _encounters:
		encounter.reset()
	_is_armed = true


func _on_completed(encounter: Encounter) -> void:
	_next = (_next + 1) % _encounters.size()
	encounter_completed.emit(StringName(encounter.name))


func _make_ring() -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = trigger_radius_m - 0.12
	mesh.outer_radius = trigger_radius_m
	var material := StandardMaterial3D.new()
	material.albedo_color = RING_COLOR
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = material
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	ring.mesh = mesh
	ring.scale.y = 0.2
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ring
