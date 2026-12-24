class_name ScoreField
extends AppButton
## One line of the notepad: sketch, name and points, all by hand. In colored pencil stands what
## the current throw would bring; the chosen line is marked and circled; what counts is written in
## ink.

enum Look { EMPTY, OFFER, CHOSEN, FILLED }

const GLYPH := 52.0
const _INSET := 18.0
const _POINTS_WIDTH := 116.0
const _NAME_SIZE := 57
const _WRITE_SEC := 0.38

var category: YatziRules.Category

var _palette: TablePalette
var _look := Look.EMPTY
var _points := 0
## How much of the points is written, 0 to 1.
var _written := 1.0
var _write_tween: Tween
## Shows the points; it is opened from left to right while they are written.
var _entry := Control.new()


func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_ALL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_entry.clip_contents = true
	_entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_entry.draw.connect(_draw_points)
	add_child(_entry)
	resized.connect(_place_entry)


func _draw() -> void:
	if _palette == null:
		return
	var mark := Rect2(Vector2(10, size.y * 0.14), Vector2(size.x - 20, size.y * 0.72))
	if _look == Look.CHOSEN:
		Ink.highlight(self, mark, Color(_palette.accent, 0.26), category)
	elif is_pressed():
		Ink.highlight(self, mark, Color(_palette.accent, 0.12), category)
	var ink := Color(_palette.ink, 0.58 if _look == Look.FILLED else 1.0)
	var middle := size.y * 0.5
	FieldGlyph.draw(self, category, Rect2(_INSET, middle - GLYPH * 0.5, GLYPH, GLYPH), ink)
	var left := _INSET + GLYPH + 18.0
	var room := size.x - left - _POINTS_WIDTH
	var label := tr(YatziRules.name_key(category))
	var font_size := _NAME_SIZE
	while font_size > 30 and Ink.width_of(label, font_size) > room:
		font_size -= 1
	Ink.write(
		self, label, Vector2(left, middle + _drift(1) * 3.0), font_size, ink, _drift(2) * 0.015
	)


func dress(palette: TablePalette) -> void:
	_palette = palette
	_redraw()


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
	_redraw()


func look() -> Look:
	return _look


## Writes the new points onto the page.
func write() -> void:
	if _write_tween != null:
		_write_tween.kill()
	_set_written(0.0)
	_write_tween = create_tween()
	_write_tween.tween_method(_set_written, 0.0, 1.0, _WRITE_SEC)


func _set_written(value: float) -> void:
	_written = value
	_place_entry()


func _place_entry() -> void:
	_entry.position = Vector2(size.x - _POINTS_WIDTH - 6.0, 0.0)
	_entry.size = Vector2(_POINTS_WIDTH * _written, size.y)


func _redraw() -> void:
	queue_redraw()
	_entry.queue_redraw()


func _draw_points() -> void:
	if _palette == null or _look == Look.EMPTY:
		return
	var center := Vector2(_POINTS_WIDTH * 0.56, size.y * 0.5)
	if _points == 0:
		_draw_nothing(center)
		return
	var is_ink := _look == Look.FILLED
	var font_size := 78 if is_ink else 68
	var text_value := str(_points)
	var half := Ink.width_of(text_value, font_size) * 0.5
	Ink.write(
		_entry,
		text_value,
		center - Vector2(half, -_drift(3) * 3.0),
		font_size,
		_palette.ink if is_ink else _palette.accent,
		_drift(4) * 0.06,
		2
	)
	if _look == Look.CHOSEN:
		_draw_circle(center)


## Nothing to get: a small dash. Crossed out: a long, firm stroke.
func _draw_nothing(center: Vector2) -> void:
	if _look == Look.FILLED:
		var reach := Vector2(34, -5)
		Ink.stroke(_entry, center - reach, center + reach, _palette.ink, category, 6.0)
	else:
		var color := Color(_palette.ink, 0.9 if _look == Look.CHOSEN else 0.34)
		Ink.stroke(_entry, center - Vector2(13, 0), center + Vector2(13, 0), color, category)
	if _look == Look.CHOSEN:
		_draw_circle(center)


func _draw_circle(center: Vector2) -> void:
	var around := Vector2(100, minf(size.y * 0.84, 84.0))
	Ink.circle(_entry, Rect2(center - around * 0.5, around), _palette.accent)


## A small offset, -1 to 1, that belongs to this line: no two are written alike.
func _drift(what: int) -> float:
	return sin(category * 12.9 + what * 78.2)
