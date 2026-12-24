class_name CutoutWord
extends Control
## A word whose letters are cut out of colored paper, one scrap each, like a collage. Fills its
## size as large as it fits; [method pop] throws the letters onto the page one after the other.

const _LETTER_DELAY := 0.055
const _LETTER_TIME := 0.34
const _PAD := 0.13

var text := "":
	set(value):
		text = value
		_lay_out()
var colors := PackedColorArray([Color.WHITE]):
	set(value):
		colors = value
		_lay_out()
## Every seed is another collage.
var cut_seed := 1:
	set(value):
		cut_seed = value
		_lay_out()

var _pieces: Array[Piece] = []
var _time := 100.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_process(false)
	resized.connect(_lay_out)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _time > _pieces.size() * _LETTER_DELAY + _LETTER_TIME:
		set_process(false)


func _draw() -> void:
	for i in _pieces.size():
		var piece := _pieces[i]
		var t := clampf((_time - i * _LETTER_DELAY) / _LETTER_TIME, 0.0, 1.0)
		if t <= 0.0:
			continue
		# Falls onto the page: from large to its size, with a little bounce.
		var grown := 1.0 + pow(1.0 - t, 2.0) * 1.3 - sin(t * PI) * 0.10
		var turn := piece.turn + (1.0 - t) * 0.5
		var alpha := minf(t * 3.0, 1.0)
		var shadow := Transform2D(
			turn, Vector2.ONE * grown, 0.0, piece.center + Vector2(4, 7) * grown
		)
		draw_set_transform_matrix(shadow)
		draw_colored_polygon(piece.outline, Color(CutPaper.SHADOW, 0.26 * alpha))
		draw_set_transform_matrix(Transform2D(turn, Vector2.ONE * grown, 0.0, piece.center))
		CutPaper.draw_piece(get_canvas_item(), piece.outline, Color(piece.color, alpha))
		draw_string(
			YatziUi.DISPLAY_FONT,
			piece.origin,
			piece.letter,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			piece.font_size,
			Color(TablePalette.text_on(piece.color), alpha)
		)


func pop() -> void:
	_time = 0.0
	set_process(true)
	queue_redraw()


func _lay_out() -> void:
	_pieces.clear()
	queue_redraw()
	if text.is_empty() or colors.is_empty() or size.x <= 0.0 or size.y <= 0.0:
		return
	var font: Font = YatziUi.DISPLAY_FONT
	var reference := 100
	var total := 0.0
	for letter in text:
		total += _advance(font, letter, reference)
	var font_size := int(reference * minf(size.x * 0.96 / total, size.y * 0.80 / reference))
	var rng := RandomNumberGenerator.new()
	rng.seed = cut_seed
	var x := (size.x - total * font_size / reference) * 0.5
	var capital := font_size * 0.72
	var last_color := -1
	for letter in text:
		var advance := _advance(font, letter, font_size)
		if letter != " ":
			var piece := Piece.new()
			piece.letter = letter
			piece.font_size = font_size
			var glyph := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			piece.center = Vector2(
				x + advance * 0.5, size.y * 0.5 + rng.randf_range(-0.03, 0.03) * font_size
			)
			piece.origin = Vector2(-glyph * 0.5, capital * 0.5)
			piece.turn = rng.randf_range(-0.08, 0.08)
			var half := Vector2(advance * 0.53, font_size * 0.50)
			piece.outline = CutPaper.outline(
				Rect2(-half, half * 2.0), rng.randi() % 9999, font_size * 0.05
			)
			var pick := rng.randi() % colors.size()
			if pick == last_color:
				pick = (pick + 1) % colors.size()
			last_color = pick
			piece.color = colors[pick]
			_pieces.append(piece)
		x += advance


func _advance(font: Font, letter: String, font_size: int) -> float:
	if letter == " ":
		return font_size * 0.22
	var glyph := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	return glyph + font_size * _PAD


class Piece:
	extends RefCounted

	var letter: String
	var font_size: int
	var center: Vector2
	var origin: Vector2
	var turn: float
	var color: Color
	var outline: PackedVector2Array
