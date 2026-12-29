class_name WorldState extends RefCounted
## Copy of everything a fight remembers, so that a search can go back to a moment instead of fighting its way there
## again. Walks through all script variables below the given roots; resources count as constant data.
##
## Only a shortcut: what a search finds counts once it was repeated from the start without it.

const FAR_AWAY_M: float = 1000.0

## Script -> names of its variables, including those of its bases.
static var _names: Dictionary[Script, Array] = {}

## Object -> values in the order of its names.
var _values: Dictionary[Object, Array] = {}
## Body -> [transform, velocity, whether the engine thinks it stands].
var _bodies: Dictionary[CharacterBody3D, Array] = {}
## Generator -> state.
var _random: Dictionary[RandomNumberGenerator, int] = {}


static func of(roots: Array[Object]) -> WorldState:
	var state := WorldState.new()
	for root: Object in roots:
		state._visit(root)
	return state


func restore() -> void:
	for object: Object in _values:
		if not is_instance_valid(object):
			continue
		var names: Array = _names[object.get_script()]
		var values: Array = _values[object]
		for i: int in names.size():
			object.set(names[i], _copy(values[i]))
		if object is HitScanner:
			# Its shapes are no script variables, so they have to be fitted again.
			object.set(&"_fitted", null)
	for body: CharacterBody3D in _bodies:
		_restore_floor_flag(body, _bodies[body][2])
		body.global_transform = _bodies[body][0]
		body.velocity = _bodies[body][1]
	for generator: RandomNumberGenerator in _random:
		generator.state = _random[generator]


## Values of every object of the given script file, for comparing moments.
func values_of(file: String) -> Array:
	var result: Array = []
	for object: Object in _values:
		if (object.get_script() as Script).resource_path.get_file() == file:
			result.append(_values[object].filter(func(value: Variant) -> bool: return value is float or value is int or value is bool))
	return result


## The engine keeps this flag to itself, and the next move_and_slide() depends on it.
func _restore_floor_flag(body: CharacterBody3D, was_on_floor: bool) -> void:
	if body.is_on_floor() == was_on_floor:
		return
	body.velocity = Vector3.ZERO
	if was_on_floor:
		body.global_transform = _bodies[body][0]
		body.apply_floor_snap()
	else:
		body.global_position.y += FAR_AWAY_M
		body.move_and_slide()


## Containers inside containers are shared by a plain duplicate(), packed arrays included.
static func _copy(value: Variant) -> Variant:
	if value is Array:
		var list: Array = value.duplicate()
		for i: int in list.size():
			if typeof(list[i]) >= TYPE_DICTIONARY:
				list[i] = _copy(list[i])
		return list
	if value is Dictionary:
		var table: Dictionary = value.duplicate()
		for key: Variant in table:
			if typeof(table[key]) >= TYPE_DICTIONARY:
				table[key] = _copy(table[key])
		return table
	return value.duplicate() if typeof(value) >= TYPE_PACKED_BYTE_ARRAY else value


func _visit(object: Object) -> void:
	if object is RandomNumberGenerator:
		var generator := object as RandomNumberGenerator
		_random[generator] = generator.state
		return
	if object == null or object is Resource or _values.has(object):
		return
	var script := object.get_script() as Script
	if script != null:
		_values[object] = []
		for name: StringName in _names_of(script):
			var value: Variant = object.get(name)
			_values[object].append(_copy(value))
			_visit_value(value)
	if object is CharacterBody3D:
		var body := object as CharacterBody3D
		_bodies[body] = [body.global_transform, body.velocity, body.is_on_floor()]
	if object is Node:
		for child: Node in (object as Node).get_children():
			_visit(child)


func _visit_value(value: Variant) -> void:
	if value is Object:
		# Nodes are reached through the tree; following references would leave the fight.
		if is_instance_valid(value) and value is RefCounted:
			_visit(value as Object)
	elif value is Array:
		for item: Variant in value:
			_visit_value(item)
	elif value is Dictionary:
		for key: Variant in value:
			_visit_value(value[key])


static func _names_of(script: Script) -> Array:
	if not _names.has(script):
		var names: Array[StringName] = []
		for property: Dictionary in script.get_script_property_list():
			if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				names.append(property.name)
		_names[script] = names
	return _names[script]
