class_name Ink
extends RefCounted
## Drawing by hand: handwriting and strokes that are never quite straight. The same seed gives the
## same stroke, so nothing jitters when a control is drawn again.

const FONT := preload("res://ui/theme/fonts/covered/CoveredByYourGrace.ttf")
const WIDTH := 4.0


static func stroke(
	on: CanvasItem, from: Vector2, to: Vector2, color: Color, line_seed: int, width := WIDTH
) -> void:
	on.draw_polyline(_wobbly(from, to, line_seed), color, width, true)


## The outline of a shape, corner by corner; the pen doesn't end exactly where it began.
static func outline(
	on: CanvasItem, corners: PackedVector2Array, color: Color, line_seed: int, width := WIDTH
) -> void:
	var points := PackedVector2Array()
	for i in corners.size():
		points.append_array(
			_wobbly(corners[i], corners[(i + 1) % corners.size()], line_seed + i, 0.7)
		)
	on.draw_polyline(points, color, width, true)


## An open loop around [param rect], a bit more than one turn.
static func circle(on: CanvasItem, rect: Rect2, color: Color, width := WIDTH) -> void:
	var points := PackedVector2Array()
	for i in 41:
		var t := i / 40.0
		var angle := -2.3 + t * TAU * 1.12
		var reach := Vector2(cos(angle), sin(angle)) * (0.94 + 0.12 * t)
		points.append(rect.get_center() + reach * rect.size * 0.5)
	on.draw_polyline(points, color, width, true)


## A stripe of a highlighter: flat, with slanted, uneven ends.
static func highlight(on: CanvasItem, rect: Rect2, color: Color, line_seed: int) -> void:
	var rng := _rng(line_seed)
	var slant := rect.size.y * 0.16
	on.draw_colored_polygon(
		PackedVector2Array(
			[
				rect.position + Vector2(slant + rng.randf_range(-6, 6), rng.randf_range(-3, 3)),
				Vector2(rect.end.x + rng.randf_range(-6, 6), rect.position.y),
				rect.end + Vector2(-slant, rng.randf_range(-3, 3)),
				Vector2(rect.position.x + rng.randf_range(-6, 6), rect.end.y)
			]
		),
		color
	)


## Fills [param rect] with slanted pencil strokes.
static func hatch(on: CanvasItem, rect: Rect2, color: Color) -> void:
	var x := rect.position.x + 4.0
	var i := 0
	while x < rect.end.x:
		var top := Vector2(minf(x + 9.0, rect.end.x), rect.position.y + 1.0)
		stroke(on, Vector2(x, rect.end.y - 1.0), top, color, i, 4.0)
		x += 8.0
		i += 1


static func width_of(text: String, font_size: int) -> float:
	return FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## Writes [param text] with its left end and vertical middle at [param at]. [param bold]: how much
## harder the pen is pressed, in pixels.
static func write(
	on: CanvasItem, text: String, at: Vector2, font_size: int, color: Color, turn := 0.0, bold := 0
) -> void:
	on.draw_set_transform(at, turn)
	if bold > 0:
		on.draw_string_outline(
			FONT,
			Vector2(0.0, font_size * 0.3),
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size,
			bold,
			color
		)
	on.draw_string(
		FONT, Vector2(0.0, font_size * 0.3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color
	)
	on.draw_set_transform(Vector2.ZERO)


static func _wobbly(from: Vector2, to: Vector2, line_seed: int, off := 1.0) -> PackedVector2Array:
	var rng := _rng(line_seed)
	var across := (to - from).orthogonal().normalized()
	var reach := off * minf(from.distance_to(to) * 0.03 + 0.6, 2.4)
	var points := PackedVector2Array([from + across * rng.randf_range(-reach, reach)])
	for i in 3:
		points.append(from.lerp(to, (i + 1) * 0.25) + across * rng.randf_range(-reach, reach))
	points.append(to + across * rng.randf_range(-reach, reach))
	return points


static func _rng(line_seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = line_seed * 6007 + 17
	return rng
