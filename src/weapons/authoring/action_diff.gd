class_name ActionDiff extends RefCounted
## Authoring aid: says in which values two actions differ, so that nobody overwrites hand-tuned data unknowingly.
## Not used by the game.

## Files keep four decimals.
const TOLERANCE: float = 0.0002


## One line per differing value, empty if both are equal. `file` is what is on disk, `source` what would be written.
static func compare(file: Resource, source: Resource, prefix: String = "") -> Array[String]:
	var findings: Array[String] = []
	for property: Dictionary in source.get_property_list():
		if not property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE or not property.usage & PROPERTY_USAGE_STORAGE:
			continue
		findings.append_array(_values(file.get(property.name), source.get(property.name), prefix + property.name))
	return findings


static func _values(file: Variant, source: Variant, label: String) -> Array[String]:
	if file is Resource and source is Resource:
		return _resources(file, source, label)
	if file is Array and source is Array:
		return _lists(file, source, label)
	if typeof(file) >= TYPE_PACKED_BYTE_ARRAY and typeof(file) == typeof(source):
		return _packed(Array(file), Array(source), label)
	return [] if _is_same(file, source) else ["%s: file %s, source %s" % [label, file, source]]


## Shared files such as feedback are compared by name, parts of the action by their values.
static func _resources(file: Resource, source: Resource, label: String) -> Array[String]:
	if _is_shared(file) or _is_shared(source):
		return [] if file.resource_path == source.resource_path \
				else ["%s: file %s, source %s" % [label, file.resource_path, source.resource_path]]
	return compare(file, source, label + ".")


static func _is_shared(resource: Resource) -> bool:
	return resource.resource_path != "" and not resource.resource_path.contains("::")


static func _lists(file: Array, source: Array, label: String) -> Array[String]:
	if file.size() != source.size():
		return ["%s: file has %d entries, source %d" % [label, file.size(), source.size()]]
	var findings: Array[String] = []
	for i: int in file.size():
		findings.append_array(_values(file[i], source[i], "%s[%d]" % [label, i]))
	return findings


## Paths have a hundred numbers; one line is enough.
static func _packed(file: Array, source: Array, label: String) -> Array[String]:
	if file.size() != source.size():
		return ["%s: file has %d entries, source %d" % [label, file.size(), source.size()]]
	var changed := PackedInt32Array()
	for i: int in file.size():
		if not _is_same(file[i], source[i]):
			changed.append(i)
	if changed.is_empty():
		return []
	var first: int = changed[0]
	return ["%s: %d of %d entries differ, first [%d]: file %s, source %s" % [
		label, changed.size(), file.size(), first, file[first], source[first]]]


static func _is_same(a: Variant, b: Variant) -> bool:
	if typeof(a) != typeof(b):
		return false
	if a is float:
		return absf(a - b) <= TOLERANCE
	if a is Vector2 or a is Vector3:
		return a.distance_to(b) <= TOLERANCE
	return a == b
