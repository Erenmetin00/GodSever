class_name PerfRunner extends Node
## Measures every frame of the scene it is part of (Performance Budget 9).
##
## Arguments after "--", all optional:
##   --out=<absolute path>  --warmup=10  --duration=60  --ticks=60  --vsync=off
##   --commit=<hash>  --load=res://<scene> (added next to the runner)

## Nodes of a benchmark scene that measure something themselves. They have begin_measuring(),
## bench_name(), bench_report() -> Dictionary and bench_objections() -> Array[String].
const PARTS := &"bench_parts"
const FRAME_LIMIT_MS: float = 16.7
const HITCH_LIMIT_MS: float = 33.0
const COMPILATION_SOURCES: Dictionary[String, RenderingServer.RenderingInfo] = {
	"canvas": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
	"mesh": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
	"surface": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
	"draw": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
	"specialization": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION,
}

## How many PARTS must report. A part whose script failed to load would otherwise be missing without a word.
@export var expected_parts: int = 0

var _args: BenchArgs
var _warmup_usec: int
var _duration_usec: int
var _started: int = 0
var _last_frame: int = 0
var _is_measuring: bool = false
var _compilations_before: Dictionary = {}

var _frame_ms := PackedFloat64Array()
var _physics_ms := PackedFloat64Array()
var _gpu_ms := PackedFloat64Array()
var _draw_calls := PackedFloat64Array()
var _primitives := PackedFloat64Array()
var _video_memory_mb := PackedFloat64Array()


func _ready() -> void:
	_args = BenchArgs.from_command_line()
	_warmup_usec = roundi(_args.number("warmup", 10.0) * 1e6)
	_duration_usec = roundi(_args.number("duration", 60.0) * 1e6)
	BenchSetup.apply(get_window(), _args)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var extra: String = _args.text("load")
	if extra:
		var scene := load(extra) as PackedScene
		if scene == null:
			printerr("BENCH: cannot load ", extra)
			get_tree().quit(1)
			return
		add_child(scene.instantiate())
	_started = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	if _is_measuring:
		_record(now - _last_frame)
		if now - _started >= _duration_usec:
			_finish()
	elif now - _started >= _warmup_usec:
		_is_measuring = true
		_started = now
		_compilations_before = _compilations()
		get_tree().call_group(PARTS, &"begin_measuring")
	_last_frame = now


func _record(frame_usec: int) -> void:
	_frame_ms.append(frame_usec / 1000.0)
	_physics_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	_gpu_ms.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	_draw_calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	_primitives.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	_video_memory_mb.append(
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0)


func _finish() -> void:
	set_process(false)
	var compilations: Dictionary = _compilations()
	var total: int = 0
	for source: String in compilations:
		compilations[source] -= _compilations_before[source]
		total += compilations[source]
	var environment: Dictionary = BenchSetup.describe(get_viewport(), _args)
	var frame: Dictionary = BenchStats.summarize(_frame_ms)
	frame.share_within_16_7_ms = BenchStats.share_within(_frame_ms, FRAME_LIMIT_MS)
	frame.share_within_20_ms = BenchStats.share_within(_frame_ms, 20.0)
	frame.over_33_ms = _frame_ms.size() - roundi(BenchStats.share_within(_frame_ms, HITCH_LIMIT_MS) * _frame_ms.size())
	var report: Dictionary = {
		benchmark = "perf",
		scene = get_tree().current_scene.scene_file_path,
		loaded_scene = _args.text("load"),
		warmup_s = _warmup_usec / 1e6,
		duration_s = _duration_usec / 1e6,
		not_valid_for_acceptance_because = BenchSetup.objections(environment),
		environment = environment,
		frame_ms = frame,
		gpu_ms = BenchStats.summarize(_gpu_ms),
		# The engine refreshes this monitor once per second with the slowest tick of it.
		slowest_tick_per_second_ms = BenchStats.summarize(_physics_ms),
		draw_calls = BenchStats.summarize(_draw_calls),
		primitives = BenchStats.summarize(_primitives),
		video_memory_mb = BenchStats.summarize(_video_memory_mb),
		pipeline_compilations = {total = total, by_source = compilations},
	}
	_add_parts(report)
	get_tree().quit(BenchSetup.finish(report, _args))


func _add_parts(report: Dictionary) -> void:
	var found: int = get_tree().get_nodes_in_group(PARTS).size()
	if found < expected_parts:
		(report.not_valid_for_acceptance_because as Array[String]).append(
				"%d of %d measuring parts are missing" % [expected_parts - found, expected_parts])
	for part: Node in get_tree().get_nodes_in_group(PARTS):
		report[part.call(&"bench_name")] = part.call(&"bench_report")
		var objections: Array[String] = part.call(&"bench_objections")
		(report.not_valid_for_acceptance_because as Array[String]).append_array(objections)


func _compilations() -> Dictionary:
	var result: Dictionary = {}
	for source: String in COMPILATION_SOURCES:
		result[source] = RenderingServer.get_rendering_info(COMPILATION_SOURCES[source])
	return result
