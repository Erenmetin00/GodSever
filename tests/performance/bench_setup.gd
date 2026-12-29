class_name BenchSetup extends RefCounted
## Same window, same engine settings and same description of the machine for every
## benchmark. Performance Budget 1: a number without these is worthless.

const RESOLUTION := Vector2i(1920, 1080)


static func apply(window: Window, args: BenchArgs) -> void:
	Engine.max_fps = 0
	Engine.physics_ticks_per_second = roundi(args.number("ticks", 60.0))
	# Borderless, because a title bar on a 1080p display would shrink the picture.
	window.mode = Window.MODE_WINDOWED
	window.borderless = true
	window.size = RESOLUTION
	window.move_to_center()
	var vsync: bool = args.is_on("vsync", false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)


static func describe(viewport: Viewport, args: BenchArgs) -> Dictionary:
	var rendered := Vector2i(viewport.get_texture().get_size())
	return {
		commit = args.text("commit", "unknown"),
		time_utc = Time.get_datetime_string_from_system(true),
		build = "debug" if OS.is_debug_build() else "release",
		exported = OS.has_feature("template"),
		engine = Engine.get_version_info().string,
		headless = is_headless(),
		resolution = [rendered.x, rendered.y],
		resolution_ok = rendered == RESOLUTION,
		rendering_method = RenderingServer.get_current_rendering_method(),
		rendering_driver = RenderingServer.get_current_rendering_driver_name(),
		gpu = RenderingServer.get_video_adapter_name(),
		gpu_api = RenderingServer.get_video_adapter_api_version(),
		cpu = OS.get_processor_name(),
		vsync = _vsync_name(DisplayServer.window_get_vsync_mode()),
		vsync_requested = "enabled" if args.is_on("vsync", false) else "disabled",
		display_hz = DisplayServer.screen_get_refresh_rate(),
		physics_ticks_per_second = Engine.physics_ticks_per_second,
		physics_interpolation = viewport.get_tree().physics_interpolation,
	}


static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


## Reasons why the result must not be used for acceptance. Empty = usable.
static func objections(environment: Dictionary) -> Array[String]:
	var result: Array[String] = []
	if environment.headless:
		result.append("headless: nothing was rendered")
	if not environment.resolution_ok:
		result.append("resolution is not 1920x1080")
	if environment.vsync != environment.vsync_requested:
		result.append("V-Sync is not as requested")
	if environment.build != "release":
		result.append("not a release build")
	return result


## Prints the report and writes it to --out. Returns the exit code.
static func finish(report: Dictionary, args: BenchArgs) -> int:
	var json: String = JSON.stringify(report, "  ", false)
	print(json)
	var path: String = args.text("out")
	if path.is_empty():
		print("BENCH: no --out=<absolute path>, nothing written")
		return 0
	if not path.is_absolute_path():
		printerr("BENCH: --out must be an absolute path: ", path)
		return 1
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("BENCH: cannot write %s: %s" % [path, error_string(FileAccess.get_open_error())])
		return 1
	file.store_string(json + "\n")
	file.close()
	print("BENCH: written ", path)
	return 0


static func _vsync_name(mode: DisplayServer.VSyncMode) -> String:
	return ["disabled", "enabled", "adaptive", "mailbox"][mode]
