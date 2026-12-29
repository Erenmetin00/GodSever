extends Node3D
## Renders the telegraph symbols with their real shader and measures them for colour-blind eyes (K-17).
## godot --path . --resolution 960x600 scenes/vfx/vision_check.tscn -- --out=<folder>
## Prints one table per kind of vision and writes a sheet: rows = backgrounds, columns = classes, blocks = vision.

const TELEGRAPH_SCENE: PackedScene = preload("res://scenes/vfx/telegraph_view.tscn")
const K := HitData.AttackClass
const CLASSES: Array[HitData.AttackClass] = [K.CRUSHING, K.UNPARRYABLE, K.CLASH]
const CLASS_NAMES: Array[String] = ["crushing", "unparryable", "clash"]
## Art Direction 3 and 4, from dark to bright.
const BACKGROUNDS: Dictionary[String, Color] = {
	"soot": Color("1c1f26"), "stone": Color("3a3d45"), "evening dust": Color("a8461f"),
	"faded gold": Color("b08d4a"), "bone": Color("d9cfb8"), "white": Color("ffffff"),
}
const PROGRESS: Array[float] = [0.1, 0.5, 1.0]
const CUT: int = 220
## Pixels between the lit shape and the place it is compared with.
const NEAR: int = 5
const CAMERA_M: float = 6.0

var _symbol: MeshInstance3D
var _environment := Environment.new()
## [class][background] -> picture at full progress.
var _full: Dictionary[Vector2i, Image] = {}
## [class][progress] -> what is lit, on soot.
var _masks: Dictionary[Vector2i, PackedByteArray] = {}
## Colour of each class as it arrives on the screen.
var _fills: Array[Color] = []


func _ready() -> void:
	var view: TelegraphView = TELEGRAPH_SCENE.instantiate()
	add_child(view)
	view.set_process(false)
	_symbol = view.get_node("Symbol")
	var camera := Camera3D.new()
	camera.fov = 70.0
	camera.position.z = CAMERA_M
	add_child(camera)
	camera.make_current()
	_environment.background_mode = Environment.BG_COLOR
	# As in the rooms: tone mapping moves colours, so only the picture on the screen counts.
	_environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	camera.environment = _environment
	_symbol.set_instance_shader_parameter(&"size", view.config.size_m)
	_symbol.set_instance_shader_parameter(&"opacity", 1.0)
	_symbol.visible = true
	await _render_all(view.config)
	for index: int in CLASSES.size():
		_fills.append(_main_color(_full[Vector2i(index, 0)]))
		print("%s: data %s, on screen %s" % [CLASS_NAMES[index], view.config.colors[CLASSES[index]].to_html(false), _fills[index].to_html(false)])
	_report()
	_save_sheet()
	get_tree().quit()


func _render_all(config: TelegraphConfig) -> void:
	for index: int in CLASSES.size():
		_symbol.set_instance_shader_parameter(&"shape", CLASSES[index])
		_symbol.set_instance_shader_parameter(&"tint", config.colors[CLASSES[index]])
		for step: int in PROGRESS.size():
			_symbol.set_instance_shader_parameter(&"progress", PROGRESS[step])
			_masks[Vector2i(index, step)] = _mask_of(await _picture(BACKGROUNDS["soot"]))
		for place: int in BACKGROUNDS.size():
			_full[Vector2i(index, place)] = await _picture(BACKGROUNDS.values()[place])


func _picture(background: Color) -> Image:
	_environment.background_color = background
	for frame: int in 3:
		await RenderingServer.frame_post_draw
	var picture: Image = get_viewport().get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	return picture.get_region(Rect2i((picture.get_size() - Vector2i.ONE * CUT) / 2, Vector2i.ONE * CUT))


## 1 where the symbol is lit. Brightness only, so the comparison of shapes knows no colour.
func _mask_of(picture: Image) -> PackedByteArray:
	var mask := PackedByteArray()
	for y: int in CUT:
		for x: int in CUT:
			mask.append(1 if ColorVision.luminance(picture.get_pixel(x, y)) > 0.08 else 0)
	return mask


## The colour most lit pixels have; edges and outline are the smaller part.
func _main_color(picture: Image) -> Color:
	var counts: Dictionary[int, int] = {}
	var best: int = 0
	for y: int in CUT:
		for x: int in CUT:
			var color: Color = picture.get_pixel(x, y)
			if ColorVision.luminance(color) > 0.08:
				var key: int = color.to_rgba32()
				counts[key] = counts.get(key, 0) + 1
				if counts[key] > counts.get(best, 0):
					best = key
	return Color.hex(best)


func _report() -> void:
	for kind: ColorVision.Kind in ColorVision.Kind.values():
		print("\n== %s, contrast at the edge" % ColorVision.NAMES[kind])
		for place: int in BACKGROUNDS.size():
			var line: String = "%-13s" % BACKGROUNDS.keys()[place]
			for index: int in CLASSES.size():
				var fill: Color = _fills[index]
				line += "  %s %4.1f" % [CLASS_NAMES[index], _edge_contrast(_full[Vector2i(index, place)], fill, kind)]
			print(line)
		for pair: Vector2i in [Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2)]:
			var a: Color = ColorVision.seen(_fills[pair.x], kind)
			var b: Color = ColorVision.seen(_fills[pair.y], kind)
			print("%s / %s: colour difference %.0f, contrast %.2f" % [CLASS_NAMES[pair.x], CLASS_NAMES[pair.y],
					ColorVision.difference(a, b), ColorVision.contrast(a, b)])
	print("\n== shape alone, share of lit pixels both symbols have in common")
	for step: int in PROGRESS.size():
		for pair: Vector2i in [Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2)]:
			print("progress %.1f %s / %s: %.0f %%" % [PROGRESS[step], CLASS_NAMES[pair.x], CLASS_NAMES[pair.y],
					100.0 * _overlap(_masks[Vector2i(pair.x, step)], _masks[Vector2i(pair.y, step)])])


## Contrast at the edge of the lit shape: the best one within NEAR pixels, as an eye finds the edge there. The value
## is the one that 90 % of the edge reach, so a few weak places count.
func _edge_contrast(picture: Image, fill: Color, kind: ColorVision.Kind) -> float:
	var found: Array[float] = []
	var seen_fill: Color = ColorVision.seen(fill, kind)
	for y: int in range(NEAR, CUT - NEAR, 2):
		for x: int in range(NEAR, CUT - NEAR, 2):
			if not _is_like(picture.get_pixel(x, y), fill, 0.02):
				continue
			var best: float = 1.0
			var is_edge: bool = false
			for turn: int in 8:
				var step := Vector2i((Vector2.RIGHT.rotated(TAU * turn / 8.0) * NEAR).round())
				var other: Color = picture.get_pixel(x + step.x, y + step.y)
				if not _is_like(other, fill, 0.25):
					is_edge = true
					best = maxf(best, ColorVision.contrast(seen_fill, ColorVision.seen(other, kind)))
			if is_edge:
				found.append(best)
	found.sort()
	return found[floori(found.size() * 0.1)] if not found.is_empty() else 1.0


func _is_like(a: Color, b: Color, limit: float) -> bool:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() < limit


func _overlap(a: PackedByteArray, b: PackedByteArray) -> float:
	var both: int = 0
	var any: int = 0
	for index: int in a.size():
		both += a[index] & b[index]
		any += a[index] | b[index]
	return float(both) / maxi(any, 1)


func _save_sheet() -> void:
	var folder: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			folder = argument.trim_prefix("--out=")
	if folder == "":
		return
	var kinds: Array = ColorVision.Kind.values()
	var small: int = floori(CUT * 0.5)
	var sheet: Image = Image.create_empty(small * 3 * kinds.size(), small * BACKGROUNDS.size(), false, Image.FORMAT_RGB8)
	for kind: int in kinds.size():
		for cell: Vector2i in _full:
			var picture: Image = ColorVision.seen_image(_full[cell], kinds[kind])
			picture.resize(small, small, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(picture, Rect2i(0, 0, small, small), Vector2i(kind * 3 + cell.x, cell.y) * small)
	sheet.save_png(folder.path_join("telegraph_vision.png"))
