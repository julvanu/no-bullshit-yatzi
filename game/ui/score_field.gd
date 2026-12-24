class_name ScoreField
extends AppButton
## One line of the score sheet: picture, name and points. Shows what the current throw would
## bring; the chosen line is inverted, a new entry is stamped onto the paper.

enum Look { EMPTY, OFFER, CHOSEN, FILLED }

const GLYPH := 58.0
const _INSET := 20.0

var category: YatziRules.Category
var palette: TablePalette
var paper: Color

var _look := Look.EMPTY
var _points := 0
## 1: just hit the paper, 0: dry.
var _stamp := 0.0
var _stamp_tween: Tween


func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_ALL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())


func _draw() -> void:
	if palette == null:
		return
	var ink := palette.ink
	if _look == Look.CHOSEN:
		var piece := CutPaper.outline(
			Rect2(Vector2(4, 3), size - Vector2(8, 6)), category + 40, 5.0
		)
		CutPaper.draw_piece(get_canvas_item(), piece, ink)
		ink = paper
	var quiet := Color(ink, 0.62 if _look == Look.FILLED else 1.0)
	var middle := size.y * 0.5
	FieldGlyph.draw(self, category, Rect2(_INSET, middle - GLYPH * 0.5, GLYPH, GLYPH), quiet)
	var font := get_theme_default_font()
	var left := _INSET + GLYPH + 20.0
	var room := size.x - left - 118.0
	var font_size := 36
	var label := tr(YatziRules.name_key(category))
	while font_size > 24 and _width(font, label, font_size) > room:
		font_size -= 1
	draw_string(
		font,
		Vector2(left, middle + font_size * 0.34),
		label,
		HORIZONTAL_ALIGNMENT_LEFT,
		room,
		font_size,
		quiet
	)
	_draw_points(ink, middle)


## Shows the line for the state of the game.
func show_state(game: YatziMatch, chosen: bool) -> void:
	disabled = not game.can_score(category)
	if not game.is_open(category):
		_look = Look.FILLED
		_points = game.points_in(category)
	elif not game.has_throw():
		_look = Look.EMPTY
	else:
		_look = Look.CHOSEN if chosen else Look.OFFER
		_points = game.potential(category)
	queue_redraw()


func look() -> Look:
	return _look


## The new points hit the paper.
func stamp() -> void:
	if _stamp_tween != null:
		_stamp_tween.kill()
	_stamp_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_stamp_tween.tween_method(_set_stamp, 1.0, 0.0, 0.26)


func _set_stamp(value: float) -> void:
	_stamp = value
	queue_redraw()


func _draw_points(ink: Color, middle: float) -> void:
	var right := size.x - _INSET
	if _look == Look.EMPTY:
		draw_line(
			Vector2(right - 62, middle + 18), Vector2(right, middle + 18), Color(ink, 0.35), 3.0
		)
		return
	if _points == 0:
		# Nothing to get, or crossed out.
		var is_struck := _look == Look.FILLED
		var length := 62.0 if is_struck else 30.0
		var dash := Color(ink, 1.0 if is_struck or _look == Look.CHOSEN else 0.38)
		draw_line(
			Vector2(right - length, middle), Vector2(right, middle), dash, 9.0 * (1.0 + _stamp)
		)
		return
	var color := ink
	if _look == Look.OFFER:
		color = palette.accent
	var font: Font = YatziUi.DISPLAY_FONT
	var font_size := 46
	var text_value := str(_points)
	var width := _width(font, text_value, font_size)
	var grown := 1.0 + maxf(_stamp, -0.2) * 1.6
	draw_set_transform(Vector2(right - width * 0.5, middle), -0.12 * _stamp, Vector2.ONE * grown)
	draw_string(
		font,
		Vector2(-width * 0.5, font_size * 0.36),
		text_value,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		Color(color, color.a * (1.0 - maxf(_stamp, 0.0) * 0.6))
	)
	draw_set_transform(Vector2.ZERO)


func _width(font: Font, label: String, font_size: int) -> float:
	return font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
