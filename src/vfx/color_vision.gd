class_name ColorVision extends RefCounted
## Simulates how people with a colour vision deficiency see a picture, and measures what is left of a difference.
## Matrices: Machado, Oliveira, Fernandes 2009, "A Physiologically-based Model for Simulation of Color Vision
## Deficiency", severity 1.0, for linear RGB. A model, not a person: good at finding problems, no proof of comfort.

enum Kind { NORMAL, PROTAN, DEUTAN, TRITAN, GREY }

const NAMES: Array[String] = ["normal", "protan", "deutan", "tritan", "grey"]

## Rows for red, green and blue.
const MATRICES: Dictionary[Kind, Array] = {
	Kind.PROTAN: [Vector3(0.152286, 1.052583, -0.204868), Vector3(0.114503, 0.786281, 0.099216), Vector3(-0.003882, -0.048116, 1.051998)],
	Kind.DEUTAN: [Vector3(0.367322, 0.860646, -0.227968), Vector3(0.280085, 0.672501, 0.047413), Vector3(-0.011820, 0.042940, 0.968881)],
	Kind.TRITAN: [Vector3(1.255528, -0.076749, -0.178779), Vector3(-0.078411, 0.930809, 0.147602), Vector3(0.004733, 0.691367, 0.303900)],
}


static func seen(color: Color, kind: Kind) -> Color:
	if kind == Kind.NORMAL:
		return color
	var linear: Color = color.srgb_to_linear()
	if kind == Kind.GREY:
		var light: float = luminance(color)
		return Color(light, light, light, color.a).linear_to_srgb()
	var from := Vector3(linear.r, linear.g, linear.b)
	var rows: Array = MATRICES[kind]
	var to := Vector3((rows[0] as Vector3).dot(from), (rows[1] as Vector3).dot(from), (rows[2] as Vector3).dot(from))
	to = to.clamp(Vector3.ZERO, Vector3.ONE)
	return Color(to.x, to.y, to.z, color.a).linear_to_srgb()


static func seen_image(image: Image, kind: Kind) -> Image:
	var result: Image = image.duplicate()
	for y: int in result.get_height():
		for x: int in result.get_width():
			result.set_pixel(x, y, seen(result.get_pixel(x, y), kind))
	return result


## Relative luminance of WCAG 2.
static func luminance(color: Color) -> float:
	var linear: Color = color.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b


## 1 to 21. WCAG asks for 3 for symbols that carry a meaning.
static func contrast(a: Color, b: Color) -> float:
	var first: float = luminance(a)
	var second: float = luminance(b)
	return (maxf(first, second) + 0.05) / (minf(first, second) + 0.05)


## CIE76 difference in CIELAB, D65. About 2 is just visible side by side; colours that have to be told apart in
## passing need far more.
static func difference(a: Color, b: Color) -> float:
	return _lab(a).distance_to(_lab(b))


static func _lab(color: Color) -> Vector3:
	var linear: Color = color.srgb_to_linear()
	var x: float = _lab_part((0.4124 * linear.r + 0.3576 * linear.g + 0.1805 * linear.b) / 0.95047)
	var y: float = _lab_part(luminance(color))
	var z: float = _lab_part((0.0193 * linear.r + 0.1192 * linear.g + 0.9505 * linear.b) / 1.08883)
	return Vector3(116.0 * y - 16.0, 500.0 * (x - y), 200.0 * (y - z))


static func _lab_part(value: float) -> float:
	return pow(value, 1.0 / 3.0) if value > 0.008856 else 7.787 * value + 16.0 / 116.0
