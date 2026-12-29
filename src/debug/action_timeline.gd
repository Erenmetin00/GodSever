class_name ActionTimeline extends RefCounted
## Draws an action as text, one character per authored frame, with the frames on which it can be interrupted.
## Asks a spare ActionRunner instead of repeating the cancel rules, so it cannot disagree with the game.

const KINDS: Dictionary[String, ActionRunner.Cancel] = {
	"dash/guard": ActionRunner.Cancel.DASH, "jump": ActionRunner.Cancel.JUMP, "attack": ActionRunner.Cancel.ATTACK,
}
const LABEL_WIDTH: int = 11

var _action: ActionData
var _connected: bool = false
var _rows := PackedStringArray()


func lines(runner: ActionRunner) -> PackedStringArray:
	if runner.action != _action or runner.has_connected() != _connected:
		_action = runner.action
		_connected = runner.has_connected()
		_rows = _cancel_rows()
	var result := PackedStringArray([
		"timeline   %s%s%s" % ["S".repeat(_action.startup_frames), "A".repeat(_action.active_frames),
			"R".repeat(_action.recovery_frames)],
		" ".repeat(LABEL_WIDTH + maxi(runner.frame() - 1, 0)) + "^",
	])
	result.append_array(_rows)
	return result


func _cancel_rows() -> PackedStringArray:
	var result := PackedStringArray()
	var spare := ActionRunner.new()
	for label: String in KINDS:
		spare.interrupt()
		spare.request(_action)
		var row: String = ""
		for frame: int in range(1, _action.total_frames() + 1):
			# A contact cannot count before the first active frame has been played.
			if _connected and frame == _action.startup_frames + 2:
				spare.mark_connected()
			row += "#" if spare.can_cancel(KINDS[label]) else "."
			spare.advance(1.0)
		result.append(label.rpad(LABEL_WIDTH) + row)
	spare.free()
	return result
