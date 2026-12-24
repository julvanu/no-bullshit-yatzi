class_name FieldGlyph
extends RefCounted
## Little pictures of the 13 fields: pips for the upper section, stacked blocks for the lower.


static func draw(on: CanvasItem, category: YatziRules.Category, rect: Rect2, color: Color) -> void:
	if YatziRules.is_upper(category):
		_draw_pips(on, category + 1, rect, color)
		return
	match category:
		YatziRules.Category.THREE_OF_A_KIND:
			_draw_columns(on, [3], rect, color)
		YatziRules.Category.FOUR_OF_A_KIND:
			_draw_columns(on, [2, 2], rect, color)
		YatziRules.Category.FULL_HOUSE:
			_draw_columns(on, [3, 2], rect, color)
		YatziRules.Category.SMALL_STRAIGHT:
			_draw_stairs(on, 4, rect, color)
		YatziRules.Category.LARGE_STRAIGHT:
			_draw_stairs(on, 5, rect, color)
		YatziRules.Category.YATZI:
			_draw_star(on, rect, color)
		YatziRules.Category.CHANCE:
			_draw_wave(on, rect, color)


## Points of the pips of [param value], from -1 to 1.
static func pips(value: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	if value % 2 == 1:
		points.append(Vector2.ZERO)
	if value >= 2:
		points.append_array([Vector2(-1, 1), Vector2(1, -1)])
	if value >= 4:
		points.append_array([Vector2(-1, -1), Vector2(1, 1)])
	if value == 6:
		points.append_array([Vector2(-1, 0), Vector2(1, 0)])
	return points


static func _draw_pips(on: CanvasItem, value: int, rect: Rect2, color: Color) -> void:
	var box := rect.grow(-rect.size.x * 0.04)
	var outline := CutPaper.outline(box, value * 3, rect.size.x * 0.04)
	outline.append(outline[0])
	on.draw_polyline(outline, color, rect.size.x * 0.075, true)
	for at in pips(value):
		on.draw_circle(
			rect.get_center() + at * rect.size.x * 0.24,
			rect.size.x * 0.085,
			color,
			true,
			-1.0,
			true
		)


static func _draw_block(on: CanvasItem, rect: Rect2, color: Color, block_seed: int) -> void:
	CutPaper.draw_piece(
		on.get_canvas_item(), CutPaper.outline(rect, block_seed, rect.size.x * 0.08), color
	)


static func _draw_columns(on: CanvasItem, columns: Array[int], rect: Rect2, color: Color) -> void:
	var step := rect.size.x / 3.0
	var left := rect.get_center().x - columns.size() * step * 0.5
	for c in columns.size():
		for i in columns[c]:
			var at := Vector2(left + c * step, rect.end.y - (i + 1) * step)
			_draw_block(on, Rect2(at, Vector2.ONE * step * 0.84), color, c * 5 + i + 1)


static func _draw_stairs(on: CanvasItem, steps: int, rect: Rect2, color: Color) -> void:
	var width := rect.size.x / steps
	for i in steps:
		var height := rect.size.y * (0.28 + 0.72 * i / (steps - 1.0))
		var block := Rect2(rect.position.x + i * width, rect.end.y - height, width * 0.78, height)
		_draw_block(on, block, color, i + 2)


static func _draw_star(on: CanvasItem, rect: Rect2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		var reach := rect.size.x * (0.54 if i % 2 == 0 else 0.25)
		points.append(rect.get_center() + Vector2.from_angle(TAU * i / 10.0 - PI / 2.0) * reach)
	CutPaper.draw_piece(on.get_canvas_item(), points, color)


static func _draw_wave(on: CanvasItem, rect: Rect2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 25:
		var t := i / 24.0
		points.append(rect.position + Vector2(t, 0.5 + 0.26 * sin(t * TAU * 1.5)) * rect.size)
	on.draw_polyline(points, color, rect.size.x * 0.17, true)
