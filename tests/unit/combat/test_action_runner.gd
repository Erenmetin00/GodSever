extends GutTest

const C := ActionRunner.Cancel

var runner: ActionRunner


func before_each() -> void:
	runner = ActionRunner.new()
	add_child_autofree(runner)


func _action(commitment: ActionData.Commitment, cancel: int = 14, is_launcher: bool = false) -> ActionData:
	var action := ActionData.new()
	action.startup_frames = 8
	action.active_frames = 3
	action.recovery_frames = 15
	action.cancel_frame = cancel
	action.commitment = commitment
	if is_launcher:
		var hit := HitData.new()
		hit.flags = HitData.FLAG_LAUNCH
		action.hits = [hit]
	return action


## Frames (1..26) that `kind` may replace, i.e. where the new action would play its first frame.
func _legal(action: ActionData, kind: ActionRunner.Cancel, connects: bool = false) -> Array[int]:
	runner.interrupt()
	runner.request(action)
	var result: Array[int] = []
	for next: int in range(1, action.total_frames() + 1):
		if runner.can_cancel(kind):
			result.append(next)
		runner.advance(1.0)
		if connects and runner.frame() == 9:
			runner.mark_connected()
	return result


func _frames(first: int, last: int) -> Array[int]:
	var result: Array[int] = []
	result.assign(range(first, last + 1))
	return result


func test_free_dash_everywhere_but_active() -> void:
	var expected: Array[int] = _frames(1, 8) + _frames(12, 26)
	assert_eq(_legal(_action(ActionData.Commitment.FREE), C.DASH), expected)
	assert_eq(_legal(_action(ActionData.Commitment.FREE), C.GUARD), expected)


func test_free_attack_and_jump_from_cancel() -> void:
	assert_eq(_legal(_action(ActionData.Commitment.FREE), C.ATTACK), _frames(14, 26))
	assert_eq(_legal(_action(ActionData.Commitment.FREE), C.JUMP), _frames(14, 26))


func test_firm_dash_until_4_before_active_then_from_cancel() -> void:
	assert_eq(_legal(_action(ActionData.Commitment.FIRM), C.DASH), _frames(1, 4) + _frames(14, 26))


func test_firm_finisher() -> void:
	var action: ActionData = _action(ActionData.Commitment.FIRM, ActionData.FINISHER)
	assert_eq(_legal(action, C.DASH), _frames(1, 4) + _frames(20, 26))
	assert_eq(_legal(action, C.ATTACK), _frames(1, 0), "follows through to its end")


func test_firm_jump_needs_a_hit() -> void:
	assert_eq(_legal(_action(ActionData.Commitment.FIRM), C.JUMP), _frames(1, 0))
	assert_eq(_legal(_action(ActionData.Commitment.FIRM), C.JUMP, true), _frames(14, 26))


func test_launcher_jumps_right_after_active_when_it_hit() -> void:
	assert_eq(_legal(_action(ActionData.Commitment.FIRM, 14, true), C.JUMP, true), _frames(12, 26))


func test_commit_locks_until_8_after_active() -> void:
	var action: ActionData = _action(ActionData.Commitment.COMMIT, ActionData.FINISHER)
	assert_eq(_legal(action, C.DASH), _frames(20, 26))
	assert_eq(_legal(action, C.JUMP, true), _frames(1, 0))
	assert_eq(_legal(action, C.ART), _frames(20, 26))


func test_phases_at_half_frames() -> void:
	runner.request(_action(ActionData.Commitment.FREE))
	var seen: Dictionary[int, int] = {}
	while not runner.is_complete():
		runner.advance(0.5)
		seen[runner.phase()] = seen.get(runner.phase(), 0) + 1
	assert_eq(seen, {
		ActionRunner.Phase.STARTUP: 16, ActionRunner.Phase.ACTIVE: 6, ActionRunner.Phase.RECOVERY: 30
	} as Dictionary[int, int])


func test_illegal_request_changes_nothing() -> void:
	var first: ActionData = _action(ActionData.Commitment.FREE)
	runner.request(first)
	runner.advance(9.0)
	assert_false(runner.request(_action(ActionData.Commitment.FREE)))
	assert_eq(runner.action, first)


func test_skip_shortens_the_startup() -> void:
	runner.request(_action(ActionData.Commitment.FREE), 4)
	runner.advance(1.0)
	assert_eq(runner.frame(), 5)


func test_completed_action_frees_everything() -> void:
	watch_signals(runner)
	var action: ActionData = _action(ActionData.Commitment.COMMIT, ActionData.FINISHER)
	runner.request(action)
	runner.advance(26.0)
	assert_true(runner.can_cancel(C.ATTACK))
	assert_true(runner.finish_if_complete())
	assert_signal_emitted_with_parameters(runner, "action_finished", [action, ActionRunner.Finish.COMPLETED])


func test_motion_reaches_its_keys() -> void:
	var action := ActionData.new()
	action.motion_keys = [Vector2(0, 0), Vector2(8, 0.2), Vector2(12, 1.2)]
	assert_almost_eq(action.motion_at(8.0), 0.2, 0.0001)
	assert_almost_eq(action.motion_at(10.0), 0.7, 0.0001)
	assert_almost_eq(action.motion_at(40.0), 1.2, 0.0001)
