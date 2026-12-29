class_name BondLine extends Control
## Drawing of Defiance: an engraved line that fills towards the next rank, and below it one bond per rank above the
## lowest. A bond that was overcome is cut through and its halves have slipped. Form alone tells the rank; colour
## only supports it.

const LINE_Y: float = 5.0
const BOND_TOP: float = 16.0
const BOND_BOTTOM: float = 42.0
const BOND_GAP: float = 20.0
## How far the halves of a cut bond slip apart.
const SLIP: Vector2 = Vector2(3.5, 1.5)

@export var ink: Color
## Below everything, keeps the drawing readable in front of bright walls.
@export var backing: Color
@export_range(0.0, 1.0) var resting_opacity: float = 0.45

var bonds: int = 5
## 0..1 of the line.
var filled: float = 0.0
## Start of the part that was just won, shown brighter.
var fresh_from: float = 0.0
var fresh_opacity: float = 0.0
## Bonds that are cut; a fraction is a cut in progress.
var cuts: float = 0.0


func _draw() -> void:
	var from := Vector2(0.0, LINE_Y)
	draw_line(from - Vector2(2.0, 0.0), Vector2(size.x + 2.0, LINE_Y), backing, 8.0)
	draw_line(from, Vector2(size.x, LINE_Y), Color(ink, ink.a * resting_opacity), 1.5)
	if filled > 0.0:
		draw_line(from, Vector2(size.x * filled, LINE_Y), ink, 4.0)
	if fresh_opacity > 0.0 and filled > fresh_from:
		draw_line(Vector2(size.x * fresh_from, LINE_Y), Vector2(size.x * filled, LINE_Y), Color(Color.WHITE, fresh_opacity), 4.0)
	for index: int in bonds:
		_draw_bond(size.x - (bonds - 1 - index) * BOND_GAP - SLIP.x - 2.0, clampf(cuts - index, 0.0, 1.0))


func _draw_bond(x: float, cut: float) -> void:
	var top := Vector2(x, BOND_TOP)
	var bottom := Vector2(x, BOND_BOTTOM)
	if cut <= 0.0:
		_stroke(top, bottom, resting_opacity)
		return
	var middle: float = (BOND_TOP + BOND_BOTTOM) * 0.5
	var slip: Vector2 = SLIP * cut
	# The cut is slanted, so the inner ends reach a little past the middle.
	_stroke(top + Vector2(slip.x, -slip.y), Vector2(x + slip.x, middle + 1.5 - slip.y), 1.0)
	_stroke(Vector2(x - slip.x, middle - 1.5 + slip.y), bottom + Vector2(-slip.x, slip.y), 1.0)


func _stroke(from: Vector2, to: Vector2, opacity: float) -> void:
	draw_line(from, to, backing, 7.0)
	draw_line(from, to, Color(ink, ink.a * opacity), 3.0)
