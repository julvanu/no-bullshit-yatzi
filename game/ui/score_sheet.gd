class_name ScoreSheet
extends PanelContainer
## The score sheet: a spiral notepad, filled in by hand. Upper section on the left, lower one on
## the right; every line is a button.

signal field_tapped(category: YatziRules.Category)

## Height of the binding on top, and of the rest of the page below the last line.
const BINDING := 54.0
const FOOT := 16.0
const LINES := 7
const _SIDE := 10.0
## Where the page begins: the wire of the binding stands out above it.
const _PAGE_TOP := 14.0
const _RING_STEP := 50.0

var _palette: TablePalette
var _fields: Dictionary[YatziRules.Category, ScoreField] = {}
var _bonus := BonusLine.new()


func _init() -> void:
	var margins := StyleBoxEmpty.new()
	margins.content_margin_left = _SIDE
	margins.content_margin_right = _SIDE
	margins.content_margin_top = BINDING
	margins.content_margin_bottom = FOOT
	add_theme_stylebox_override(&"panel", margins)
	var sides := YatziUi.row(0)
	add_child(sides)
	for part in 2:
		var lines := YatziUi.column(0)
		lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sides.add_child(lines)
		for category: YatziRules.Category in YatziRules.Category.values():
			if YatziRules.is_upper(category) == (part == 0):
				var line := ScoreField.new()
				line.category = category
				line.pressed.connect(func() -> void: field_tapped.emit(category))
				_fields[category] = line
				lines.add_child(line)
		if part == 0:
			lines.add_child(_bonus)


func _draw() -> void:
	if _palette == null:
		return
	var page := Rect2(0.0, _PAGE_TOP, size.x, size.y - _PAGE_TOP - 6.0)
	_draw_pages(page)
	var line_height := (size.y - BINDING - FOOT) / LINES
	for i in LINES + 1:
		var y := BINDING + i * line_height
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(_palette.ink, 0.14), 2.0)
	# The two sections are divided by hand.
	var middle := size.x * 0.5
	Ink.stroke(
		self,
		Vector2(middle, BINDING + 10.0),
		Vector2(middle, size.y - FOOT - 8.0),
		Color(_palette.ink, 0.5),
		3,
		3.0
	)
	_draw_binding()


func dress(palette: TablePalette) -> void:
	_palette = palette
	for category in _fields:
		_fields[category].dress(palette)
	_bonus.palette = palette
	_bonus.queue_redraw()
	queue_redraw()


## [param chosen]: the chosen category, or -1.
func show_state(game: YatziMatch, chosen: int) -> void:
	for category in _fields:
		_fields[category].show_state(game, category == chosen)
	_bonus.show_sum(game.upper_sum())


func field(category: YatziRules.Category) -> ScoreField:
	return _fields[category]


## The page on top of the ones that are still empty.
func _draw_pages(page: Rect2) -> void:
	var item := get_canvas_item()
	var under := [
		[Vector2(8, 13), CutPaper.SHADOW],
		[Vector2(4, 6), _palette.paper_alt],
		[Vector2(2, 3), _palette.paper.darkened(0.12)],
		[Vector2.ZERO, _palette.paper],
	]
	for sheet: Array in under:
		var offset: Vector2 = sheet[0]
		var fill: Color = sheet[1]
		var points := CutPaper.outline(Rect2(page.position + offset, page.size), 21, 2.0)
		CutPaper.draw_piece(item, points, fill)


## Punched holes, and the wire that runs through them and over the edge.
func _draw_binding() -> void:
	var count := int((size.x - 40.0) / _RING_STEP)
	var left := (size.x - (count - 1) * _RING_STEP) * 0.5
	for i in count:
		var hole := Vector2(left + i * _RING_STEP, 38.0)
		draw_circle(hole, 7.5, Color(0.05, 0.06, 0.12, 0.62), true, -1.0, true)
		for wire: Array in [[Color(0.22, 0.23, 0.28), 7.0], [Color(0.80, 0.82, 0.86), 3.0]]:
			var color: Color = wire[0]
			var width: float = wire[1]
			for side: float in [-3.5, 3.5]:
				var from := hole + Vector2(side, 0.0)
				var top := Vector2(hole.x + side + 3.0, 5.0)
				draw_polyline(
					PackedVector2Array(
						[from, from.lerp(top, 0.5) + Vector2(-2, 0), top, top + Vector2(4, 4)]
					),
					color,
					width * 0.8,
					true
				)
