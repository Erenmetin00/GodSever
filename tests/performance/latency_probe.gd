class_name LatencyProbe extends Node
## Measures how long an input event needs inside the engine: from its arrival until the
## first physics tick that knows it, and until the end of the frame that contains the tick.
##
## A second thread creates the events at random times, independent of ticks and frames.
## The engine buffers them and hands them over once per frame, which is also what
## happens with the events of real devices.
##
## Arguments after "--", all optional:
##   --out=<absolute path>  --ticks=60|120  --vsync=on|off  --count=300  --warmup=3
##   --seed=1  --commit=<hash>

const SCOPE := "Software latency only. Not included: device and USB, time in the Windows queue \
before the engine reads it, GPU work, compositor and display. Click to photon is therefore longer."
## No keyboard sends it by accident and nothing in the game is bound to it.
const PROBE_KEY: Key = KEY_F20
const MIN_GAP_USEC: int = 35000
const MAX_GAP_USEC: int = 75000

var _args: BenchArgs
var _count: int
var _thread := Thread.new()
var _is_started: bool = false
var _started: int

## Written by the thread before the event is handed over, read only for received events.
var _sent_usec := PackedInt64Array()
var _sent_tick := PackedInt64Array()
var _received: int = 0
var _ticked: int = 0
var _framed: int = 0
var _tick_ms := PackedFloat64Array()
var _frame_ms := PackedFloat64Array()
var _ticks_needed := PackedFloat64Array()
var _frames: int = 0


func _ready() -> void:
	_args = BenchArgs.from_command_line()
	_count = maxi(roundi(_args.number("count", 300.0)), 1)
	_sent_usec.resize(_count)
	_sent_tick.resize(_count)
	BenchSetup.apply(get_window(), _args)
	# Only what the engine buffers may be fed from another thread.
	Input.use_accumulated_input = true
	_started = Time.get_ticks_usec()
	if BenchSetup.is_headless():
		# Without a display no frame is drawn; the next frame start is the closest moment.
		get_tree().process_frame.connect(_on_frame_end)
	else:
		RenderingServer.frame_post_draw.connect(_on_frame_end)


func _exit_tree() -> void:
	if _thread.is_started():
		_thread.wait_to_finish()


func _process(_delta: float) -> void:
	_frames += 1
	if not _is_started and Time.get_ticks_usec() - _started >= _args.number("warmup", 3.0) * 1e6:
		_is_started = true
		_started = Time.get_ticks_usec()
		_frames = 0
		_thread.start(_send_events.bind(roundi(_args.number("seed", 1.0))))
	if _framed == _count:
		_finish()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and key.physical_keycode == PROBE_KEY:
		_received += 1


func _physics_process(_delta: float) -> void:
	while _ticked < _received:
		_tick_ms.append((Time.get_ticks_usec() - _sent_usec[_ticked]) / 1000.0)
		_ticks_needed.append(Engine.get_physics_frames() - _sent_tick[_ticked])
		_ticked += 1


func _on_frame_end() -> void:
	while _framed < _ticked:
		_frame_ms.append((Time.get_ticks_usec() - _sent_usec[_framed]) / 1000.0)
		_framed += 1


func _send_events(random_seed: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = random_seed
	for i: int in _count:
		OS.delay_usec(random.randi_range(MIN_GAP_USEC, MAX_GAP_USEC))
		var press := InputEventKey.new()
		press.physical_keycode = PROBE_KEY
		press.pressed = true
		var release := press.duplicate() as InputEventKey
		release.pressed = false
		_sent_tick[i] = Engine.get_physics_frames()
		_sent_usec[i] = Time.get_ticks_usec()
		Input.parse_input_event(press)
		Input.parse_input_event(release)


func _finish() -> void:
	set_process(false)
	var seconds: float = (Time.get_ticks_usec() - _started) / 1e6
	var environment: Dictionary = BenchSetup.describe(get_viewport(), _args)
	var ticks: Dictionary = BenchStats.summarize(_ticks_needed)
	var report: Dictionary = {
		benchmark = "latency",
		scope = SCOPE,
		not_valid_for_acceptance_because = BenchSetup.objections(environment),
		environment = environment,
		events = _count,
		average_fps = _frames / seconds,
		event_to_tick_ms = BenchStats.summarize(_tick_ms),
		ticks_until_known = {max = ticks.max, avg = ticks.avg},
		event_to_end_of_frame_ms = BenchStats.summarize(_frame_ms),
		end_of_frame = "next frame start (headless)" if BenchSetup.is_headless() else "RenderingServer.frame_post_draw",
		note = "Interpolated objects are drawn up to one tick (%.1f ms) behind the simulation, on top of these values."
			% (1000.0 / Engine.physics_ticks_per_second),
	}
	get_tree().quit(BenchSetup.finish(report, _args))
