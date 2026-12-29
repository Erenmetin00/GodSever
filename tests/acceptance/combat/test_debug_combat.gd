extends GutTest
## Combat part of the debug tools: timeline, readout, hit shapes, and single steps of the director.

const OVERLAY := "res://scenes/debug/debug_overlay.tscn"


class ShapeView extends Node:
	var enabled: bool = false

	func _ready() -> void:
		add_to_group(&"hit_debug_views")


func after_each() -> void:
	get_tree().paused = false


func test_timeline_marks_phases_cursor_and_cancels() -> void:
	var runner := ActionRunner.new()
	add_child_autofree(runner)
	runner.request(CancelMatrix.make_action([6, 3, 15, 12], ActionData.Commitment.FIRM, false, true))
	runner.advance(7.0)
	var timeline := ActionTimeline.new()
	assert_eq(Array(timeline.lines(runner)), [
		"timeline   SSSSSSAAARRRRRRRRRRRRRRR",
		"                 ^",
		"dash/guard ##.........#############",
		"jump       ........................",
		"attack     ...........#############",
	])
	runner.mark_connected()
	assert_eq(timeline.lines(runner)[3], "jump       .........###############", "a launcher that hit")


func test_readout_during_a_fight() -> void:
	var bench: CombatBench = CombatBench.create(self, CombatKit.fakes())
	bench.add_player()
	bench.add_enemy("levy", 1.8)
	await get_tree().physics_frame
	await get_tree().physics_frame
	bench.step(10)
	var readout := CombatReadout.new()
	assert_string_contains(_text(readout, bench), "action     -")
	bench.source.tap(InputActions.LIGHT)
	bench.step(14)
	var text: String = _text(readout, bench)
	assert_string_contains(text, "action     gs_l1 13/38 ACTIVE, connected")
	assert_string_contains(text, "defence    open")
	assert_string_contains(text, "opponent   levy ")
	assert_string_contains(text, " m, health 136/180, poise 2/10")
	assert_string_contains(text, "last hit   player > levy, gs_l1: HIT, 44.0 damage, 8.0 stagger")
	bench.source.tap(InputActions.DASH)
	bench.step(9)
	assert_string_contains(_text(readout, bench), "ground dash 4 PERFECT")
	bench.free()


func test_defence_texts() -> void:
	var defense := ReferenceDefense.new()
	defense.config = CombatKit.fakes().config()
	add_child_autofree(defense)
	defense.begin_guard()
	defense.advance(4.0)
	assert_eq(CombatReadout._defence_text(defense), "guard 4 PARRY")
	defense.advance(5.0)
	assert_eq(CombatReadout._defence_text(defense), "guard 9")
	defense.reset()
	defense.begin_dodge(true, true)
	defense.advance(7.0)
	var hit := HitResult.new()
	hit.outcome = HitResult.Outcome.PERFECT_DODGE
	defense.note_result(hit)
	assert_eq(CombatReadout._defence_text(defense), "air dash 7 I-FRAMES, RIPOSTE")


func test_readout_survives_missing_parts() -> void:
	var readout := CombatReadout.new()
	assert_string_contains("\n".join(readout.lines(null, null)), "action     -")
	var body: CharacterBody3D = autofree(CharacterBody3D.new())
	assert_string_contains("\n".join(readout.lines(body, null)), "defence    -")
	var unready: ProbeActor = autofree(ProbeActor.new())
	assert_string_contains("\n".join(readout.lines(unready, null)), "health     -")


func test_f4_toggles_hit_shapes_also_for_later_nodes() -> void:
	var overlay: DebugOverlay = (load(OVERLAY) as PackedScene).instantiate()
	add_child_autofree(overlay)
	var early := ShapeView.new()
	add_child_autofree(early)
	await _tap(KEY_F4)
	assert_true(early.enabled)
	var late := ShapeView.new()
	add_child_autofree(late)
	await get_tree().process_frame
	assert_true(late.enabled, "spawned while shapes are visible")
	await _tap(KEY_F4)
	assert_false(early.enabled or late.enabled)
	assert_false(overlay.visible, "independent of F3")


## Pausing must stop the whole order of a tick, and a step must run it exactly once.
func test_frame_step_runs_one_tick_of_the_director() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bench: CombatBench = CombatBench.create(self, CombatKit.fakes())
	bench.add_player()
	bench.process_mode = Node.PROCESS_MODE_PAUSABLE
	bench.director.set_physics_process(true)
	var stepper := FrameStepper.new()
	add_child_autofree(stepper)
	await _engine_ticks(12)
	bench.source.tap(InputActions.LIGHT)
	stepper.toggle_pause()
	await _engine_ticks(5)
	assert_eq(bench.player.runner.frame(), 0, "halted")
	for frame: int in range(1, 5):
		stepper.step()
		await _engine_ticks(4)
		assert_eq(bench.player.runner.frame(), frame)
	stepper.toggle_pause()
	bench.free()
	process_mode = Node.PROCESS_MODE_INHERIT


func _text(readout: CombatReadout, bench: CombatBench) -> String:
	return "\n".join(readout.lines(bench.player, null))


func _engine_ticks(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame
	await get_tree().process_frame


func _tap(key: Key) -> void:
	Input.parse_input_event(DeviceEvents.key(key))
	Input.parse_input_event(DeviceEvents.key(key, false))
	await get_tree().process_frame
	await get_tree().process_frame
