extends GutTest
## ActionRunner against the cancel rules, and the matrix against planted mistakes.


class EarlyRunner extends ActionRunner:
	## Every rule comes one frame early.
	func can_cancel(kind: Cancel) -> bool:
		elapsed += 1.0
		var result: bool = super.can_cancel(kind)
		elapsed -= 1.0
		return result


class MashingRunner extends ActionRunner:
	## Whiffed heavies may be jump cancelled.
	func can_cancel(kind: Cancel) -> bool:
		var before: bool = _has_connected
		_has_connected = true
		var result: bool = super.can_cancel(kind)
		_has_connected = before
		return result


class HalfFrameRunner extends ActionRunner:
	## Rounds up, which is invisible at 60 Hz.
	func can_cancel(kind: Cancel) -> bool:
		var exact: float = elapsed
		elapsed = ceilf(elapsed)
		var result: bool = super.can_cancel(kind)
		elapsed = exact
		return result


class OpenFinisherRunner extends ActionRunner:
	func can_cancel(kind: Cancel) -> bool:
		return super.can_cancel(kind) or (action.is_finisher() and _after_lock(floori(elapsed) + 1))


func test_every_tag_kind_and_frame(ticks: int = use_parameters([1, 2])) -> void:
	var findings: Array[String] = CancelMatrix.check(ActionRunner.new, ticks)
	assert_eq(findings.size(), 0, "%d Hz, first: %s" % [60 * ticks, "\n    ".join(findings.slice(0, 8))])


func test_mistakes_are_caught() -> void:
	for spoiled: GDScript in [EarlyRunner, MashingRunner, OpenFinisherRunner]:
		assert_gt(CancelMatrix.check(spoiled.new, 1).size(), 0)
	assert_eq(CancelMatrix.check(HalfFrameRunner.new, 1).size(), 0, "correct at 60 Hz")
	assert_gt(CancelMatrix.check(HalfFrameRunner.new, 2).size(), 0, "wrong at 120 Hz")
