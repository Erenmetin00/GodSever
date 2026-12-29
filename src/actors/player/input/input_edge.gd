class_name InputEdge extends RefCounted
## One physical button, key or trigger going down or up.

## Source text as defined by InputBindings.source_of().
var source: String
## Gamepad index, or InputDeviceState.KEYBOARD_MOUSE.
var device: int
var pressed: bool
## A release caused by focus loss or a lost gamepad, not by the player. It must not trigger anything.
var cancelled: bool = false


static func create(edge_source: String, edge_device: int, is_pressed: bool) -> InputEdge:
	var edge := InputEdge.new()
	edge.source = edge_source
	edge.device = edge_device
	edge.pressed = is_pressed
	return edge
