extends GutTest
## The arithmetic of the benchmarks. Their real use needs a window and is not tested here.


func test_percentiles_of_known_values() -> void:
	var values := PackedFloat64Array()
	for i: int in range(1000, 0, -1):
		values.append(i)
	var summary: Dictionary = BenchStats.summarize(values)
	assert_eq(summary.count, 1000)
	assert_almost_eq(summary.avg as float, 500.5, 0.0001)
	assert_eq([summary.min, summary.p50, summary.p95, summary.p99, summary.p99_9, summary.max],
		[1.0, 500.0, 950.0, 990.0, 999.0, 1000.0])


func test_single_and_missing_values() -> void:
	assert_eq(BenchStats.summarize(PackedFloat64Array([7.0])).p99_9, 7.0)
	assert_eq(BenchStats.summarize(PackedFloat64Array()), {count = 0})
	assert_eq(BenchStats.share_within(PackedFloat64Array(), 1.0), 0.0)


func test_share_includes_the_limit() -> void:
	assert_eq(BenchStats.share_within(PackedFloat64Array([16.0, 16.7, 16.8, 40.0]), 16.7), 0.5)


func test_arguments() -> void:
	var args: BenchArgs = BenchArgs.parse(["--ticks=120", "--vsync=on", "--out=C:/a b/x=1.json", "noise", "--warmup=abc"])
	assert_eq(args.number("ticks", 60.0), 120.0)
	assert_true(args.is_on("vsync", false))
	assert_false(args.is_on("other", false))
	assert_eq(args.text("out"), "C:/a b/x=1.json")
	assert_eq(args.number("warmup", 10.0), 10.0, "nonsense falls back to the default")


func test_unusable_results_are_marked() -> void:
	var good: Dictionary = {headless = false, resolution_ok = true, build = "release",
		vsync = "disabled", vsync_requested = "disabled"}
	assert_eq(BenchSetup.objections(good), [])
	var bad: Dictionary = {headless = true, resolution_ok = false, build = "debug",
		vsync = "enabled", vsync_requested = "disabled"}
	assert_eq(BenchSetup.objections(bad).size(), 4)


func test_scenes_can_be_instantiated() -> void:
	for scene: String in ["perf_empty", "perf_crowd", "latency_probe", "bench_launcher"]:
		var packed := load("res://tests/performance/%s.tscn" % scene) as PackedScene
		assert_not_null(packed, scene)
		if packed:
			packed.instantiate().free()
