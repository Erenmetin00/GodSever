extends Node
## Entry point for exported builds. Release templates ignore --scene, so a benchmark
## export uses this scene as its main scene and picks the benchmark by argument:
##   GodSever.exe -- --bench=perf|crowd|latency <arguments of the benchmark>

const SCENES: Dictionary[String, String] = {
	"perf": "res://tests/performance/perf_empty.tscn",
	"crowd": "res://tests/performance/perf_crowd.tscn",
	"latency": "res://tests/performance/latency_probe.tscn",
}


func _ready() -> void:
	var bench: String = BenchArgs.from_command_line().text("bench", "perf")
	if not SCENES.has(bench):
		printerr("BENCH: unknown --bench=%s, known: %s" % [bench, ", ".join(SCENES.keys())])
		get_tree().quit(1)
		return
	get_tree().change_scene_to_file.call_deferred(SCENES[bench])
