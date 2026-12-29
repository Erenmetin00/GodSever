extends GutTest
## Same input, same result; and nothing in the simulation may need the Visual node.

const RUNS: int = 100
const SCRIPT_FRAMES: float = 200.0


func make_player() -> CharacterBody3D:
	fail_test("make_player() is not overridden")
	return null


func test_100_runs_of_one_script_are_identical() -> void:
	var reference: String = await play(make_player())
	if reference.is_empty():
		return
	var identical: int = 1
	for _i: int in RUNS - 1:
		if await play(make_player()) == reference:
			identical += 1
	assert_eq(identical, RUNS, "bit-identical runs")


func test_the_script_really_moves_the_player() -> void:
	var player: CharacterBody3D = make_player()
	if player == null:
		return
	var bench: PlayerBench = await start(player)
	await bench.run(MotionMath.ticks(SCRIPT_FRAMES), act.bind(bench.source))
	# Otherwise 100 players standing still would count as deterministic.
	assert_gt(MotionMath.horizontal_distance(bench.samples[0].position, bench.samples[-1].position), 5.0)
	assert_eq(bench.count_events(&"jumped", false), 2, "ground jumps")
	assert_eq(bench.count_events(&"jumped", true), 1, "air jumps")
	assert_eq(bench.count_events(&"dash_started", false), 1, "ground dashes")
	assert_eq(bench.count_events(&"dash_started", true), 1, "air dashes")


func test_player_works_without_visual() -> void:
	var complete: CharacterBody3D = make_player()
	var bare: CharacterBody3D = make_player()
	if complete == null or bare == null:
		return
	var visual: Node = bare.get_node_or_null(^"Visual")
	assert_not_null(visual, "the player has a node called Visual")
	if visual:
		bare.remove_child(visual)
		visual.free()
	var expected: String = await play(complete)
	assert_ne(expected, "", "the complete player ran")
	assert_eq(await play(bare), expected, "same movement with and without Visual")


## Hash of the complete run, or "" if there was no run.
func play(player: CharacterBody3D) -> String:
	if player == null:
		return ""
	var bench: PlayerBench = await start(player)
	await bench.run(MotionMath.ticks(SCRIPT_FRAMES), act.bind(bench.source))
	var trace: String = ""
	for sample: MotionSample in bench.samples:
		trace += sample.fingerprint()
	bench.queue_free()
	await get_tree().physics_frame
	return trace.sha256_text()


func start(player: CharacterBody3D) -> PlayerBench:
	# Every run begins at the same place between two frames.
	await PlayerBench.set_tick_rate(get_tree(), 60)
	var bench := PlayerBench.new()
	add_child_autofree(bench)
	bench.setup(player)
	await bench.settle()
	return bench


## Touches every movement feature once: run, turn, dash, sprint, jump, double jump, air dash.
func act(tick: int, source: ScriptedIntentSource) -> void:
	source.move = Vector2(sin(tick * 0.05) * 0.5, 0.8)
	source.view_yaw = tick * 0.01
	source.dash_held = tick > 30 and tick < 80
	if tick == 30 or tick == 125:
		source.press(InputActions.DASH)
	if tick in [80, 105, 180]:
		source.press(InputActions.JUMP)
