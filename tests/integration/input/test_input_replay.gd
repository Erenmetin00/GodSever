extends GutTest
## A recording gives the same intents and the same buffer in every tick, also after a trip through a file.

const A := preload("res://src/core/input_actions.gd")
const FILE := "user://test_recording.json"
const TICKS: int = 600
const KEYS: Array[Key] = [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_SHIFT, KEY_CTRL, KEY_E, KEY_Q, KEY_F, KEY_1]
const BUTTONS: Array[JoyButton] = [
	JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK,
]

var random: RandomNumberGenerator


func before_each() -> void:
	InputBindings.reset()
	random = RandomNumberGenerator.new()
	random.seed = 4711


func after_each() -> void:
	Engine.physics_ticks_per_second = 60


func after_all() -> void:
	DirAccess.remove_absolute(FILE)


func _send_random_events() -> void:
	for i: int in random.randi_range(0, 2):
		var event: InputEvent
		match random.randi_range(0, 2):
			0:
				var key := InputEventKey.new()
				key.physical_keycode = KEYS[random.randi() % KEYS.size()]
				key.pressed = random.randf() < 0.6
				event = key
			1:
				var button := InputEventJoypadButton.new()
				button.button_index = BUTTONS[random.randi() % BUTTONS.size()]
				button.pressed = random.randf() < 0.6
				event = button
			_:
				var motion := InputEventJoypadMotion.new()
				motion.axis = [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_TRIGGER_LEFT][random.randi() % 3]
				motion.axis_value = random.randf_range(-1.0, 1.0)
				event = motion
		Input.parse_input_event(event)
	Input.flush_buffered_events()


## The state after a tick, with every bit of the floats. Then acts on the buffer like a simulation would.
func _step(source: IntentSource, tick: int) -> String:
	var intent: PlayerIntent = source.sample()
	var parts: Array = [
		var_to_bytes(intent.move).hex_encode(), InputRecorder.encode_float(intent.view_yaw),
		InputRecorder.encode_float(intent.screen_yaw),
		intent.dash_held, intent.jump_held, source.buffer.held_actions(),
		var_to_bytes(intent.lock_direction).hex_encode(), var_to_bytes(intent.aim_direction).hex_encode(),
	]
	for entry: BufferedInput in source.buffer.entries():
		parts.append([entry.action, entry.direction, entry.held, InputRecorder.encode_float(entry.age_frames),
			InputRecorder.encode_float(entry.window_frames), InputRecorder.encode_float(entry.held_frames)])
	if tick % 7 == 0:
		source.buffer.consume([A.DASH, A.JUMP, A.LIGHT])
	if tick % 40 == 0:
		source.buffer.extend_windows(3.0)
	return str(parts)


func _record(recorder: InputRecorder) -> Array[String]:
	var source := PlayerInput.new()
	add_child_autofree(source)
	source.buffer.extra_window_frames = 2.0
	source.view_yaw_provider = func() -> float: return random.randf_range(-PI, PI)
	source.screen_yaw_provider = func() -> float: return random.randf_range(-PI, PI)
	source.reference_direction_provider = func() -> Vector3: return Vector3.FORWARD
	source.lock_direction_provider = func() -> Vector3:
		return Vector3.ZERO if random.randf() < 0.3 else Vector3(random.randfn(), random.randfn(), random.randfn())
	source.aim_direction_provider = func(_move: Vector3) -> Vector3:
		return Vector3.ZERO if random.randf() < 0.3 else Vector3(random.randfn(), random.randfn(), random.randfn())
	recorder.attach(source)
	# _step() returns the state only, so the recorder gets the intent from a wrapper.
	var wrapper := CapturingSource.new()
	wrapper.inner = source
	wrapper.recorder = recorder
	wrapper.buffer = source.buffer
	var states: Array[String] = []
	for tick: int in TICKS:
		_send_random_events()
		states.append(_step(wrapper, tick))
	wrapper.free()
	recorder.detach()
	return states


func _replay(data: Dictionary) -> Array[String]:
	var replay := ReplayIntentSource.new()
	add_child_autofree(replay)
	assert_true(replay.load_recording(data))
	assert_eq(replay.tick_count(), TICKS)
	var states: Array[String] = []
	for tick: int in TICKS:
		states.append(_step(replay, tick))
	assert_true(replay.is_finished())
	return states


func test_replay_equals_recording_at_every_rate() -> void:
	for rate: int in [60, 120, 144] as Array[int]:
		Engine.physics_ticks_per_second = rate
		var recorder := InputRecorder.new()
		var recorded: Array[String] = _record(recorder)
		var distinct: Dictionary = {}
		for state: String in recorded:
			distinct[state] = true
		assert_gt(distinct.size(), TICKS / 2, "the recording must contain real activity")
		assert_eq(recorder.save_file(FILE), OK)
		var loaded: Dictionary = InputRecorder.load_file(FILE)
		assert_true(_replay(recorder.to_dict()) == recorded, "from memory at %d Hz" % rate)
		assert_true(_replay(loaded) == recorded, "from file at %d Hz" % rate)
		assert_true(_replay(loaded) == recorded, "second run at %d Hz" % rate)


func test_scripted_presses_before_the_tick_are_reproduced() -> void:
	var scripted := ScriptedIntentSource.new()
	add_child_autofree(scripted)
	var recorder := InputRecorder.new()
	recorder.attach(scripted)
	scripted.press(A.JUMP)
	recorder.capture(scripted.sample())
	var replay := ReplayIntentSource.new()
	add_child_autofree(replay)
	replay.load_recording(recorder.to_dict())
	replay.sample()
	assert_eq(replay.buffer.entries()[0].age_frames, scripted.buffer.entries()[0].age_frames)


func test_after_the_end_nothing_is_held() -> void:
	var scripted := ScriptedIntentSource.new()
	add_child_autofree(scripted)
	var recorder := InputRecorder.new()
	recorder.attach(scripted)
	scripted.dash_held = true
	scripted.press(A.DASH)
	recorder.capture(scripted.sample())
	var replay := ReplayIntentSource.new()
	add_child_autofree(replay)
	watch_signals(replay)
	replay.load_recording(recorder.to_dict())
	assert_true(replay.sample().dash_held)
	assert_signal_emit_count(replay, "finished", 1)
	assert_false(replay.sample().dash_held)
	assert_false(replay.buffer.is_held(A.DASH))


func test_damaged_recordings_are_refused() -> void:
	var good: Dictionary = {"version": InputRecorder.VERSION, "ticks_per_second": 60, "extra_window_frames": 0, "ticks": []}
	var replay := ReplayIntentSource.new()
	add_child_autofree(replay)
	assert_true(replay.load_recording(good))
	for lock: Array in [[], [1, 0, 0]] as Array[Array]:
		var tick: Array = [0, 0, "0000000000000000", 0, [["p", "jump", 0]], lock, lock, "0000000000000000"]
		assert_true(replay.load_recording(good.merged({"ticks": [tick]}, true)), "the base of the damaged ones is good")
	for change: Dictionary in [
		{"version": 1}, {"version": InputRecorder.VERSION + 1}, {"ticks": 3}, {"ticks": [[0, 0]]},
		{"ticks": [[0, 0, "xyz", 0, [], [], [], "0000000000000000"]]}, {"ticks_per_second": "fast"},
		{"ticks": [[0, 0, "0000000000000000", 0, [["q", "jump"]], [], [], "0000000000000000"]]},
		{"ticks": [[0, 0, "0000000000000000", 0, []]]},
		{"ticks": [[0, 0, "0000000000000000", 0, [], [], [], "yaw"]]},
		{"ticks": [[0, 0, "0000000000000000", 0, [], []]]},
		{"ticks": [[0, 0, "0000000000000000", 0, [], [], [1, 0], "0000000000000000"]]},
		{"ticks": [[0, 0, "0000000000000000", 0, [], [1, 0], [], "0000000000000000"]]},
		{"ticks": [[0, 0, "0000000000000000", 0, [], [1, 0, "x"], [], "0000000000000000"]]},
		{"ticks": [[0, 0, "0000000000000000", 0, [], 0, [], "0000000000000000"]]},
	] as Array[Dictionary]:
		assert_false(replay.load_recording(good.merged(change, true)), str(change))
	assert_false(replay.load_recording({}))
	assert_eq(InputRecorder.load_file("user://no_such_file.json"), {})


func test_recordings_from_before_the_soft_target_still_load() -> void:
	var replay := ReplayIntentSource.new()
	add_child_autofree(replay)
	var tick: Array = [0.5, 0, "0000000000000000", 1, [["p", "jump", 0]], [1, 0, 0]]
	assert_true(replay.load_recording({"version": 2, "ticks_per_second": 60, "extra_window_frames": 0, "ticks": [tick]}))
	var intent: PlayerIntent = replay.sample()
	assert_eq(intent.move, Vector2(0.5, 0.0))
	assert_eq(intent.lock_direction, Vector3.RIGHT)
	assert_eq(intent.aim_direction, Vector3.ZERO)
	assert_eq(intent.picture_yaw(), intent.view_yaw)
	assert_true(replay.buffer.has(A.JUMP))
	tick.append([])
	assert_false(replay.load_recording({"version": 2, "ticks_per_second": 60, "extra_window_frames": 0, "ticks": [tick]}))


func test_other_tick_rate_is_refused() -> void:
	var replay := ReplayIntentSource.new()
	add_child_autofree(replay)
	assert_false(replay.load_recording({"version": InputRecorder.VERSION, "ticks_per_second": 120, "extra_window_frames": 0, "ticks": []}))


class CapturingSource extends IntentSource:
	var inner: IntentSource
	var recorder: InputRecorder

	func sample() -> PlayerIntent:
		var intent: PlayerIntent = inner.sample()
		recorder.capture(intent)
		return intent
