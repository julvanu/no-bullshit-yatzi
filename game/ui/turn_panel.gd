class_name TurnPanel
extends PanelContainer
## Between two turns, in place of the score sheet: who is next, and how it stands. Nobody can
## throw until the next player says they have the phone.

signal ready_pressed

var ready_button := YatziUi.button("TURN_READY")

var _hint := YatziUi.label("TURN_PASS_ON", &"")
var _name := CutoutWord.new()
var _points: Array[Label] = []


func _init() -> void:
	add_theme_stylebox_override(&"panel", CutPaper.make(Color.WHITE, 27, Vector2(36, 28)))
	var column := YatziUi.column(18)
	add_child(column)
	column.add_child(_hint)
	_name.custom_minimum_size.y = 190
	_name.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_name)
	var row := YatziUi.row(24)
	column.add_child(row)
	for i in YatziDuel.PLAYERS:
		var points := YatziUi.display_label("", 44, false)
		points.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(points)
		_points.append(points)
	ready_button.custom_minimum_size.y = 156
	column.add_child(ready_button)
	ready_button.pressed.connect(func() -> void: ready_pressed.emit())


func show_turn(duel: YatziDuel) -> void:
	_name.text = YatziUi.player_name(duel.turn)
	_name.cut_seed = 11 + duel.turn
	for i in YatziDuel.PLAYERS:
		_points[i].text = "%s: %d" % [YatziUi.player_name(i), duel.players[i].total()]
	_name.pop()


func dress(palette: TablePalette) -> void:
	YatziUi.recolor_panel(self, palette.paper)
	_hint.add_theme_color_override(&"font_color", palette.ink)
	for points in _points:
		points.add_theme_color_override(&"font_color", palette.ink)
	_name.colors = palette.scraps_on(palette.paper)
	YatziUi.dress_button(ready_button, palette.button, palette.on_button, 5)
	ready_button.add_theme_font_size_override(&"font_size", 58)
