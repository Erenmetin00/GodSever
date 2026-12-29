extends GutTest
## Acceptance criterion 2 and "no lost press", with real InputEvents sent through the engine.

const TICK_RATES: Array[int] = [60, 120]
const EVENT_COUNT: int = 200
const SEED: int = 20260729
## Slots inside one tick where an event can arrive: before actors, after actors, idle time.
const SLOTS_PER_TICK: int = 3
const RENDER_FPS: int = 60
## Less than the first tick of acceleration covers at 120 Hz (2.3 mm).
const MOVED_M: float = 0.001

var _held: Array[InputEvent] = []


func make_player() -> CharacterBody3D:
	fail_test("make_player() is not overridden")
	return null


func make_input() -> IntentSource:
	fail_test("make_input() is not overridden")
	return null


func after_each() -> void:
	for event: InputEvent in _held:
		Input.parse_input_event(DeviceEvents.released(event))
	_held.clear()
	Input.flush_buffered_events()
	await PlayerBench.set_tick_rate(get_tree(), 60)


func test_player_reacts_within_1_tick(rate: int = use_parameters(TICK_RATES)) -> void:
	await PlayerBench.set_tick_rate(get_tree(), rate)
	var starters: Dictionary[String, InputEvent] = {
		"W": DeviceEvents.key(KEY_W),
		"left stick": DeviceEvents.axis(JOY_AXIS_LEFT_Y, -1.0),
		"Space": DeviceEvents.key(KEY_SPACE),
		"A button": DeviceEvents.pad(JOY_BUTTON_A),
		"Left Shift": DeviceEvents.key(KEY_SHIFT),
		"B button": DeviceEvents.pad(JOY_BUTTON_B),
	}
	for device: String in starters:
		var ticks: int = await _ticks_until_reaction(starters[device])
		if ticks < 0:
			return
		assert_between(ticks, 1, 1, "%s at %d Hz: ticks until the player moves" % [device, rate])


func test_no_press_is_lost_at_random_phases(rate: int = use_parameters(TICK_RATES)) -> void:
	await PlayerBench.set_tick_rate(get_tree(), rate)
	var input: IntentSource = make_input()
	if input == null:
		return
	var buffer := CountingBuffer.new()
	input.buffer = buffer
	add_child_autofree(input)
	await wait_physics_frames(2)
	var sent: Dictionary = await _send_random_presses(input)
	var total: int = 0
	for action: StringName in sent:
		var arrived: Array[int] = buffer.ticks_of(action)
		assert_eq(arrived.size(), (sent[action] as Array).size(), "%s presses at %d Hz" % [action, rate])
		total += arrived.size()
		_check_delays(action, sent[action] as Array, arrived)
	assert_eq(total, EVENT_COUNT, "presses that arrived")


## The engine hands over events once per rendered frame. At 120 Hz that is every second
## tick here, so an event created inside a frame may wait for both ticks of it.
func _check_delays(action: StringName, sent: Array, arrived: Array[int]) -> void:
	if arrived.size() != sent.size():
		return
	var worst: int = 0
	for i: int in sent.size():
		worst = maxi(worst, arrived[i] - (sent[i] as int))
	assert_between(worst, 0, Engine.physics_ticks_per_second / RENDER_FPS, "%s: longest delay in ticks" % action)


func _ticks_until_reaction(event: InputEvent) -> int:
	var player: CharacterBody3D = make_player()
	if player == null:
		return -1
	var input: IntentSource = make_input()
	var bench := PlayerBench.new()
	add_child_autofree(bench)
	bench.setup(player)
	bench.add_child(input)
	player.set(&"intent_source", input)
	await bench.settle()
	await bench.run(1)
	var before: Vector3 = bench.samples[-1].position
	# Between two frames, where the engine also receives the events of real devices.
	await get_tree().process_frame
	_held.append(event)
	Input.parse_input_event(event)
	bench.forget()
	await bench.run(10)
	var reaction: int = 99
	for i: int in range(bench.samples.size() - 1, -1, -1):
		if bench.samples[i].position.distance_to(before) > MOVED_M:
			reaction = i + 1
	Input.parse_input_event(DeviceEvents.released(event))
	_held.clear()
	bench.queue_free()
	await wait_physics_frames(2)
	return reaction


## Returns action -> Array of ticks in which it was sent.
func _send_random_presses(input: IntentSource) -> Dictionary:
	var plan: Array[Dictionary] = _make_plan()
	var sent: Dictionary = {}
	var clock: Dictionary = {slot = 0}
	var deliver: Callable = func(place: int) -> void:
		clock.slot = (clock.slot / SLOTS_PER_TICK + (1 if place == 0 else 0)) * SLOTS_PER_TICK + place
		while not plan.is_empty() and plan[0].slot <= clock.slot:
			var step: Dictionary = plan.pop_front()
			if step.pressed:
				var ticks: Array = sent.get_or_add(step.action, [])
				ticks.append(Engine.get_physics_frames())
			Input.parse_input_event(step.event as InputEvent)
	var before: TickHook = TickHook.create(TickHook.BEFORE_ACTORS, func() -> void: deliver.call(0))
	var actor: TickHook = TickHook.create(0, func() -> void: input.sample())
	var after: TickHook = TickHook.create(TickHook.AFTER_ACTORS, func() -> void: deliver.call(1))
	for hook: TickHook in [before, actor, after]:
		add_child_autofree(hook)
	while not plan.is_empty():
		await get_tree().process_frame
		deliver.call(2)
	await wait_physics_frames(4)
	return sent


## Presses of different actions overlap freely. The same action repeats after 4 ticks at
## the earliest (67 ms at 60 Hz). Half of the taps are shorter than any tick.
func _make_plan() -> Array[Dictionary]:
	var random := RandomNumberGenerator.new()
	random.seed = SEED
	var devices: Dictionary[StringName, InputEvent] = {
		InputActions.JUMP: DeviceEvents.key(KEY_SPACE),
		InputActions.DASH: DeviceEvents.key(KEY_SHIFT),
		InputActions.GUARD: DeviceEvents.key(KEY_CTRL),
		InputActions.WEAPON_1: DeviceEvents.key(KEY_1),
		InputActions.LIGHT: DeviceEvents.mouse(MOUSE_BUTTON_LEFT),
	}
	var free_from: Dictionary[StringName, int] = {}
	var plan: Array[Dictionary] = []
	var slot: int = 3
	for i: int in EVENT_COUNT:
		var action: StringName = devices.keys()[random.randi() % devices.size()]
		slot = maxi(slot + random.randi_range(0, 5), free_from.get(action, 0))
		var hold: int = 0 if random.randf() < 0.5 else random.randi_range(1, 3 * SLOTS_PER_TICK)
		free_from[action] = slot + 4 * SLOTS_PER_TICK
		plan.append({slot = slot, order = plan.size(), action = action, pressed = true, event = devices[action]})
		plan.append({slot = slot + hold, order = plan.size(), action = action, pressed = false,
			event = DeviceEvents.released(devices[action])})
	plan.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.slot < b.slot or (a.slot == b.slot and a.order < b.order))
	return plan
