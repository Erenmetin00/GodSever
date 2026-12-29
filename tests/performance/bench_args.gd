class_name BenchArgs extends RefCounted
## Reads "--name=value" arguments given after "--" on the command line.

var _values: Dictionary[String, String] = {}


static func from_command_line() -> BenchArgs:
	return BenchArgs.parse(OS.get_cmdline_user_args())


static func parse(arguments: PackedStringArray) -> BenchArgs:
	var result := BenchArgs.new()
	for argument: String in arguments:
		if argument.begins_with("--") and argument.contains("="):
			var name: String = argument.get_slice("=", 0).trim_prefix("--")
			result._values[name] = argument.substr(argument.find("=") + 1)
	return result


func text(name: String, fallback: String = "") -> String:
	return _values.get(name, fallback)


func number(name: String, fallback: float) -> float:
	var value: String = text(name)
	return value.to_float() if value.is_valid_float() else fallback


func is_on(name: String, fallback: bool) -> bool:
	return text(name, "on" if fallback else "off") in ["on", "true", "1"]
