class_name TickHook extends Node
## Calls a function at a fixed place inside every physics tick. Two hooks around the
## player are needed because tests must act before it moves and measure after it moved.

const BEFORE_ACTORS: int = -1000
const AFTER_ACTORS: int = 1000

var _callback: Callable


static func create(priority: int, callback: Callable) -> TickHook:
	var hook := TickHook.new()
	hook.process_physics_priority = priority
	hook._callback = callback
	return hook


func _physics_process(_delta: float) -> void:
	_callback.call()
