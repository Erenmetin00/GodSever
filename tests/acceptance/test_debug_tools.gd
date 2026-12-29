extends GutTest
## Frame stepper and overlay. A paused tree also pauses GUT's own waiting helpers, so
## these tests count engine ticks with an always-running hook.

## Player outside the tree with fixed answers, so the overlay is tested on its own.
class StillPlayer extends Player:
	func current_state() -> StringName:
		return STATE_AIRBORNE

	func dash_frame() -> int:
		return 7

	func is_sprinting() -> bool:
		return false


const OVERLAY := "res://scenes/debug/debug_overlay.tscn"

var stepper: FrameStepper
## Ticks a normal game node has seen.
var game_ticks: int = 0
var received: Array[String] = []


func before_each() -> void:
	game_ticks = 0
	received.clear()
	process_mode = Node.PROCESS_MODE_ALWAYS
	stepper = FrameStepper.new()
	add_child_autofree(stepper)
	var game: TickHook = TickHook.create(0, func() -> void: game_ticks += 1)
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child_autofree(game)
	await get_tree().process_frame
	game_ticks = 0


func after_each() -> void:
	get_tree().paused = false
	await PlayerBench.set_tick_rate(get_tree(), 60)


func test_unused_stepper_changes_nothing() -> void:
	await _engine_ticks(20)
	assert_eq(game_ticks, 20)
	assert_false(get_tree().paused)
	assert_eq(get_tree().physics_frame.get_connections().filter(
		func(c: Dictionary) -> bool: return (c.callable as Callable).get_object() == stepper), [])


func test_each_step_is_exactly_one_tick(rate: int = use_parameters([60, 120])) -> void:
	await PlayerBench.set_tick_rate(get_tree(), rate)
	game_ticks = 0
	stepper.toggle_pause()
	await _engine_ticks(5)
	assert_eq(game_ticks, 0, "halted")
	for expected: int in range(1, 6):
		stepper.step()
		await _engine_ticks(7)
		assert_eq(game_ticks, expected, "after step %d at %d Hz" % [expected, rate])
	stepper.toggle_pause()
	await _engine_ticks(10)
	assert_eq(game_ticks, 15, "resumed")


func test_physics_server_steps_together_with_the_nodes() -> void:
	var body := RigidBody3D.new()
	body.gravity_scale = 0.0
	body.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	body.linear_velocity = Vector3(6.0, 0.0, 0.0)
	body.position = Vector3(0.0, 500.0, 0.0)
	add_child_autofree(body)
	await _engine_ticks(3)
	stepper.toggle_pause()
	await _engine_ticks(3)
	var before: float = body.global_position.x
	stepper.step()
	await _engine_ticks(5)
	stepper.step()
	await _engine_ticks(5)
	# The node copies the server's result at the start of the next open tick, so two
	# steps show at least one tick of movement and never more than two.
	assert_between(body.global_position.x - before, 0.099, 0.201)


func test_slow_motion_runs_every_second_and_fourth_tick() -> void:
	for expected: Array in [[0.5, 20], [0.25, 10], [1.0, 40]]:
		stepper.cycle_speed()
		game_ticks = 0
		await _engine_ticks(40)
		assert_eq(stepper.speed(), expected[0])
		assert_eq(game_ticks, expected[1], "ticks of 40 at %.0f%%" % (stepper.speed() * 100.0))


func test_press_while_halted_arrives_with_the_next_step() -> void:
	var listener := ReferenceInput.new()
	listener.process_mode = Node.PROCESS_MODE_PAUSABLE
	var buffer := CountingBuffer.new()
	listener.buffer = buffer
	add_child_autofree(listener)
	stepper.toggle_pause()
	await _engine_ticks(3)
	for pressed: bool in [true, false]:
		Input.parse_input_event(DeviceEvents.key(KEY_SPACE, pressed))
	await _engine_ticks(5)
	assert_eq(buffer.pushes.size(), 0, "nothing while halted")
	stepper.step()
	await _engine_ticks(5)
	assert_eq(buffer.pushes.size(), 1, "exactly once with the step")


func test_keys_control_the_stepper() -> void:
	await _tap(KEY_F5)
	assert_true(stepper.is_halted())
	var before: int = game_ticks
	await _tap(KEY_F6)
	assert_eq(game_ticks, before + 1)
	await _tap(KEY_F5)
	assert_false(stepper.is_halted())
	await _tap(KEY_F7)
	assert_eq(stepper.speed(), 0.5)


func test_pause_of_the_game_is_respected() -> void:
	get_tree().paused = true
	stepper.toggle_pause()
	stepper.step()
	await _engine_ticks(5)
	assert_eq(game_ticks, 0)
	assert_true(get_tree().paused, "a pause menu must not be reopened by a debug key")


func test_overlay_survives_missing_references() -> void:
	var overlay: DebugOverlay = (load(OVERLAY) as PackedScene).instantiate()
	add_child_autofree(overlay)
	assert_false(overlay.visible, "hidden at start")
	assert_false(overlay.is_processing(), "costs nothing while hidden")
	await _tap(KEY_F3)
	assert_true(overlay.visible)
	assert_string_contains(overlay.describe(), "player     -")
	var player := StillPlayer.new()
	player.clock = null
	player.intent_source = null
	overlay.player = autofree(player)
	assert_string_contains(overlay.describe(), "buffer     -")
	assert_string_contains(overlay.describe(), "clock      -")
	overlay.stepper = null
	assert_string_contains(overlay.describe(), "lock       -")


func test_overlay_shows_player_values() -> void:
	var overlay: DebugOverlay = (load(OVERLAY) as PackedScene).instantiate()
	add_child_autofree(overlay)
	var player: Player = autofree(StillPlayer.new())
	player.velocity = Vector3(3.0, -1.5, 4.0)
	player.intent_source = autofree(ScriptedIntentSource.new())
	player.clock = autofree(CombatClock.new())
	player.clock.set_slow(&"test", 0.4)
	player.intent_source.buffer.push(InputActions.JUMP)
	player.intent_source.buffer.advance(3.0)
	overlay.player = player
	var text: String = overlay.describe()
	assert_string_contains(text, "5.00 m/s, vertical -1.50")
	assert_string_contains(text, "airborne")
	assert_string_contains(text, "dash frame 7")
	assert_string_contains(text, "0.40")
	assert_string_contains(text, "jump 5.0f")


## Waits for full engine ticks, also while the tree is paused. Ends in idle time between
## two frames, where real key presses arrive; at 120 Hz an odd count is rounded up.
func _engine_ticks(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame
	await get_tree().process_frame


func _tap(key: Key) -> void:
	Input.parse_input_event(DeviceEvents.key(key))
	Input.parse_input_event(DeviceEvents.key(key, false))
	await get_tree().process_frame
	await _engine_ticks(3)
