class_name ScoreSheet
extends HBoxContainer
## The score sheet: two pieces of paper, upper and lower section side by side.

signal field_tapped(category: YatziRules.Category)

const _GAP := 22

var _fields: Dictionary[YatziRules.Category, ScoreField] = {}
var _bonus := BonusLine.new()
var _papers: Array[PanelContainer] = []


func _init() -> void:
	add_theme_constant_override(&"separation", _GAP)
	for part in 2:
		var sheet := YatziUi.paper_panel(Color.WHITE, 11 + part * 6, Vector2(4, 10))
		sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lines := YatziUi.column(0)
		sheet.add_child(lines)
		_papers.append(sheet)
		add_child(sheet)
		for category: YatziRules.Category in YatziRules.Category.values():
			if YatziRules.is_upper(category) == (part == 0):
				var line := ScoreField.new()
				line.category = category
				line.pressed.connect(func() -> void: field_tapped.emit(category))
				_fields[category] = line
				lines.add_child(line)
		if part == 0:
			lines.add_child(_bonus)


func dress(palette: TablePalette) -> void:
	var papers: Array[Color] = [palette.paper, palette.paper_alt]
	for i in 2:
		YatziUi.recolor_panel(_papers[i], papers[i])
	for category in _fields:
		_fields[category].palette = palette
		_fields[category].paper = papers[0 if YatziRules.is_upper(category) else 1]
		_fields[category].queue_redraw()
	_bonus.palette = palette
	_bonus.queue_redraw()


## [param chosen]: the chosen category, or -1.
func show_state(game: YatziMatch, chosen: int) -> void:
	for category in _fields:
		_fields[category].show_state(game, category == chosen)
	_bonus.show_sum(game.upper_sum())


func field(category: YatziRules.Category) -> ScoreField:
	return _fields[category]
