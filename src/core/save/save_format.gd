class_name SaveFormat extends RefCounted
## Text of a save file and back. Pure, no files.
##
## The file is one JSON object: schema_version, checksum, content. The checksum covers version and content as they
## read back, so spaces and the order of keys do not matter but every value does.

enum Status { OK, MISSING, DAMAGED, NEWER_VERSION }

const KEY_VERSION: String = "schema_version"
const KEY_CHECKSUM: String = "checksum"
const KEY_CONTENT: String = "content"


static func encode(content: Dictionary, version: int) -> String:
	# Reading it once turns every number into the form it will have after loading.
	var plain: Variant = _parse(JSON.stringify(content, "", true, true))
	return _escaped(JSON.stringify({
		KEY_VERSION: version,
		KEY_CHECKSUM: _checksum(version, plain),
		KEY_CONTENT: plain,
	}, "\t", true, true))


## Files are pure ASCII. Other bytes are damage, and decoding them would only fill the log with engine errors.
static func decode_bytes(bytes: PackedByteArray, newest_version: int) -> Dictionary:
	for byte: int in bytes:
		if byte == 0 or byte > 127:
			return {"status": Status.DAMAGED}
	return decode(bytes.get_string_from_ascii(), newest_version)


## Result: status, version, content. The content is only there with status OK.
static func decode(text: String, newest_version: int) -> Dictionary:
	var data: Variant = _parse(text)
	if data is not Dictionary:
		return {"status": Status.DAMAGED}
	var file: Dictionary = data
	var stated: Variant = file.get(KEY_VERSION)
	if stated is not float or stated < 1.0 or stated != floorf(stated as float):
		return {"status": Status.DAMAGED}
	var version: int = int(stated as float)
	if file.get(KEY_CONTENT) is not Dictionary or file.get(KEY_CHECKSUM) != _checksum(version, file[KEY_CONTENT]):
		return {"status": Status.DAMAGED}
	if version > newest_version:
		return {"status": Status.NEWER_VERSION, "version": version}
	return {"status": Status.OK, "version": version, "content": file[KEY_CONTENT]}


## Letters outside ASCII as \uXXXX, beyond 16 bits as a surrogate pair.
static func _escaped(text: String) -> String:
	var result := PackedStringArray()
	for index: int in text.length():
		var code: int = text.unicode_at(index)
		if code < 128:
			result.append(text[index])
		elif code < 0x10000:
			result.append("\\u%04x" % code)
		else:
			code -= 0x10000
			result.append("\\u%04x\\u%04x" % [0xD800 + (code >> 10), 0xDC00 + (code & 0x3FF)])
	return "".join(result)


static func _checksum(version: int, content: Variant) -> String:
	return ("%d\n%s" % [version, JSON.stringify(content, "", true, true)]).sha256_text()


## Null if it is no JSON. The instance keeps quiet about errors, JSON.parse_string() would write them to the log.
static func _parse(text: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null
