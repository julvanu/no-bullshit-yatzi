class_name ResultPanel
extends PanelContainer
## The end of a game, in place of the score sheet: the total as a collage, the record, and what
## the game unlocked. A tap on a new skin uses it right away.

signal again_pressed
signal menu_pressed
signal skin_tapped(item: Cosmetic)

var again_button := YatziUi.button("RESULT_AGAIN")
var menu_button := YatziUi.button("PAUSE_MAIN_MENU")

var _headline := YatziUi.display_label("RESULT_DONE", 54)
var _total := CutoutWord.new()
var _best := YatziUi.label("", &"", false)
var _unlocked_title := YatziUi.label("RESULT_UNLOCKED")
var _unlocked := HFlowContainer.new()
var _tiles: Array[SkinTile] = []


func _init() -> void:
	add_theme_stylebox_override(&"panel", CutPaper.make(Color.WHITE, 23, Vector2(36, 28)))
	var column := YatziUi.column(14)
	add_child(column)
	column.add_child(_headline)
	_total.custom_minimum_size.y = 190
	_total.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_total)
	column.add_child(_best)
	column.add_child(_unlocked_title)
	_unlocked.alignment = FlowContainer.ALIGNMENT_CENTER
	column.add_child(_unlocked)
	var buttons := YatziUi.row(24)
	column.add_child(buttons)
	for b: AppButton in [menu_button, again_button]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(b)
	again_button.size_flags_stretch_ratio = 1.4
	again_button.pressed.connect(func() -> void: again_pressed.emit())
	menu_button.pressed.connect(func() -> void: menu_pressed.emit())


## [param old_best]: the record before this game.
func show_result(total: int, old_best: int, unlocked: Array[Cosmetic], profile: Profile) -> void:
	var is_record := total > old_best and old_best > 0
	_show("RESULT_RECORD" if is_record else "RESULT_DONE", str(total), unlocked)
	_best.text = tr("RESULT_BEST") % maxi(total, old_best)
	dress(profile)
	_total.pop()


## The end of a game for two: who won, and the points of both.
func show_duel(duel: YatziDuel, old_best: int, unlocked: Array[Cosmetic], profile: Profile) -> void:
	var points: Array[int] = [duel.players[0].total(), duel.players[1].total()]
	var winner := duel.winner()
	_show(
		tr("RESULT_WINS") % YatziUi.player_name(winner) if winner >= 0 else "RESULT_DRAW",
		"%d:%d" % points,
		unlocked
	)
	_best.text = tr("RESULT_BEST") % maxi(maxi(points[0], points[1]), old_best)
	dress(profile)
	_total.pop()


func dress(profile: Profile) -> void:
	var palette := profile.palette()
	YatziUi.recolor_panel(self, palette.paper)
	for l: Label in [_headline, _best, _unlocked_title]:
		l.add_theme_color_override(&"font_color", palette.ink)
	_total.colors = palette.scraps_on(palette.paper)
	YatziUi.dress_button(again_button, palette.button, palette.on_button, 3)
	YatziUi.dress_button(menu_button, palette.paper_alt, palette.ink, 9)
	for tile in _tiles:
		tile.show_state(profile, false)


## The translated text or the key of the headline.
func headline() -> String:
	return _headline.text


func tiles() -> Array[SkinTile]:
	return _tiles


func _show(title: String, points: String, unlocked: Array[Cosmetic]) -> void:
	_headline.text = title
	_total.text = points
	_total.cut_seed = points.to_int() + 1
	_unlocked_title.visible = not unlocked.is_empty()
	for tile in _tiles:
		tile.queue_free()
	_tiles.clear()
	for item in unlocked:
		var tile := SkinTile.new(item)
		# Up to four in a row, however many there are.
		tile.custom_minimum_size = Vector2.ONE * (190.0 if unlocked.size() <= 4 else 150.0)
		tile.pressed.connect(func() -> void: skin_tapped.emit(item))
		_unlocked.add_child(tile)
		_tiles.append(tile)
