class_name CutPaper
extends StyleBox
## A piece of paper cut out by hand: slightly crooked edges and a soft shadow. Use it like any
## other style box, for panels and buttons.

const SHADOW := Color(0.02, 0.03, 0.10, 0.20)

var color := Color.WHITE
## Every seed is another piece of paper.
var cut_seed := 1
## How far corners are off, in pixels.
var crookedness := 7.0
## Height above the table, in pixels; 0 lies flat (a pressed button).
var lift := 9.0

var _cut_for := Rect2()
var _cut := PackedVector2Array()


static func make(paper_color: Color, paper_seed := 1, padding := Vector2(36, 24)) -> CutPaper:
	var paper := CutPaper.new()
	paper.color = paper_color
	paper.cut_seed = paper_seed
	paper.content_margin_left = padding.x
	paper.content_margin_right = padding.x
	paper.content_margin_top = padding.y
	paper.content_margin_bottom = padding.y
	return paper


## The outline of a hand-cut rectangle.
static func outline(rect: Rect2, paper_seed: int, off: float) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = paper_seed * 7919
	var corners: Array[Vector2] = [
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y)
	]
	var points := PackedVector2Array()
	for i in 4:
		corners[i] += Vector2(rng.randf_range(-off, off), rng.randf_range(-off, off))
	for i in 4:
		var next := corners[(i + 1) % 4]
		points.append(corners[i])
		# The scissors were set down once per edge.
		var across := (next - corners[i]).orthogonal().normalized()
		var at := corners[i].lerp(next, rng.randf_range(0.3, 0.7))
		points.append(at + across * rng.randf_range(-off, off) * 0.5)
	return points


## Draws a polygon with a smooth edge.
static func draw_piece(item: RID, points: PackedVector2Array, fill: Color) -> void:
	RenderingServer.canvas_item_add_polygon(item, points, PackedColorArray([fill]))
	var edge := points.duplicate()
	edge.append(points[0])
	RenderingServer.canvas_item_add_polyline(item, edge, PackedColorArray([fill]), 1.5, true)


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if rect != _cut_for:
		_cut_for = rect
		_cut = outline(rect, cut_seed, crookedness)
	if lift > 0.0:
		for part: float in [1.0, 0.45]:
			RenderingServer.canvas_item_add_polygon(
				to_canvas_item,
				Transform2D(0.0, Vector2(lift * 0.6, lift) * part) * _cut,
				PackedColorArray([SHADOW])
			)
	draw_piece(to_canvas_item, _cut, color)
