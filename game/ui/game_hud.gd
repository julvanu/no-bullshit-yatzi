class_name GameHud
extends SafeAreaContainer
## The controls of the game around the tray: total on top, score sheet and buttons below; in
## their place the result at the end, or the request to pass the phone on. Only shows and
## reports; [YatziGame] decides.

## A finger went down on "Roll", and left it again.
signal shake_started
signal shake_ended
signal enter_pressed
## The free space that the tray fills has changed.
signal tray_space_changed(rect: Rect2)

const _ROW_HEIGHT := Vector2(94, 124)
const _BUTTON_HEIGHT := 156.0
## The host's pause button at the top right.
const _PAUSE_WIDTH := 128.0

var sheet := ScoreSheet.new()
var roll_button := RollButton.new()
var enter_button := YatziUi.button("")
var result := ResultPanel.new()
## Asks to pass the phone on (two players).
var turn := TurnPanel.new()

var _tray_space := Control.new()
var _total_paper := YatziUi.paper_panel(Color.WHITE, 31, Vector2(30, 8))
var _total := YatziUi.display_label("0", 76, false)
var _round := YatziUi.left_label("", &"", false)
var _best := YatziUi.left_label("", &"", false)
var _buttons := YatziUi.row(22)
var _shout := CutoutWord.new()
var _confetti := Confetti.new()
var _shown_total := 0
var _shown_game: YatziMatch
var _round_key := "GAME_ROUND"
var _count_tween: Tween
var _shout_tween: Tween


func _init() -> void:
	margin = 32
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := YatziUi.column(18)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	column.add_child(_build_total())
	_tray_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tray_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_tray_space)
	# The column moves alone when only the position of the notch or the system bar changes.
	for part: Control in [column, _tray_space]:
		part.item_rect_changed.connect(_report_tray_space)
	column.add_child(sheet)
	column.add_child(_buttons)
	column.add_child(result)
	result.visible = false
	column.add_child(turn)
	turn.visible = false
	roll_button.text = "GAME_ROLL"
	for b: AppButton in [roll_button, enter_button]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = _BUTTON_HEIGHT
		_buttons.add_child(b)
	enter_button.visible = false
	enter_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	roll_button.button_down.connect(func() -> void: shake_started.emit())
	roll_button.button_up.connect(func() -> void: shake_ended.emit())
	enter_button.pressed.connect(func() -> void: enter_pressed.emit())
	_shout.visible = false
	_shout.top_level = true


func _ready() -> void:
	super()
	_confetti.top_level = true
	add_child(_confetti)
	add_child(_shout)
	get_viewport().size_changed.connect(_size_sheet)
	_size_sheet()


func dress(profile: Profile) -> void:
	var palette := profile.palette()
	sheet.dress(palette)
	roll_button.dress(palette)
	YatziUi.dress_button(enter_button, palette.ink, palette.paper, 13)
	enter_button.add_theme_font_size_override(&"font_size", 46)
	YatziUi.recolor_panel(_total_paper, palette.paper)
	for l: Label in [_total, _round, _best]:
		l.add_theme_color_override(&"font_color", palette.ink)
	_shout.colors = palette.scraps
	result.dress(profile)
	turn.dress(palette)


## [param chosen]: the chosen category, or -1. [param is_shaking]: the player holds "Roll" down.
func show_state(game: YatziMatch, chosen: int, is_shaking := false) -> void:
	sheet.show_state(game, chosen)
	# A disabled button would not notice the finger leaving.
	roll_button.disabled = not game.can_roll() and not is_shaking
	roll_button.show_rolls(game.rolls_left())
	roll_button.modulate.a = 1.0 if game.can_roll() or game.is_rolling else 0.72
	enter_button.visible = chosen >= 0
	if chosen >= 0:
		var points := game.potential(chosen as YatziRules.Category)
		enter_button.text = tr("GAME_ENTER") % points if points > 0 else tr("GAME_STRIKE")
	_round.text = tr(_round_key) % [game.round_number(), YatziRules.ROUNDS]
	if game != _shown_game:
		# Another sheet: nothing to count up.
		_shown_game = game
		_shown_total = game.total()
	_count_to(game.total())


## One player: the record stands below the round. Call it before [method show_state].
func show_record(best: int) -> void:
	_round_key = "GAME_ROUND"
	_best.text = tr("GAME_BEST") % best
	_best.visible = best > 0


## Two players: whose sheet this is, and the points of the other one.
func show_players(duel: YatziDuel) -> void:
	_round_key = YatziUi.player_name(duel.turn) + " · %d/%d"
	_best.text = "%s: %d" % [YatziUi.player_name(1 - duel.turn), duel.other().total()]
	_best.visible = true


## Shows [member sheet] (with its buttons), [member result] or [member turn].
func show_part(part: Control) -> void:
	sheet.visible = part == sheet
	_buttons.visible = part == sheet
	result.visible = part == result
	turn.visible = part == turn


## The total and what stands beside it, for the guide.
func score_paper() -> Control:
	return _total_paper


## Throws a word into the gap between the total and the pause button for a moment: the dice stay
## in sight.
func shout(word: String) -> void:
	var total := _total_paper.get_global_rect()
	var left := total.end.x + 20.0
	var right := _tray_space.get_global_rect().end.x - _PAUSE_WIDTH - 20.0
	_shout.global_position = Vector2(left, total.position.y)
	_shout.size = Vector2(right - left, total.size.y)
	_shout.text = word
	_shout.visible = true
	_shout.modulate.a = 1.0
	_shout.pop()
	if _shout_tween != null:
		_shout_tween.kill()
	_shout_tween = create_tween()
	_shout_tween.tween_interval(1.7)
	_shout_tween.tween_property(_shout, ^"modulate:a", 0.0, 0.3)
	_shout_tween.tween_callback(_shout.hide)


## Where the word of [method shout] is.
func shout_rect() -> Rect2:
	return _shout.get_global_rect()


## Confetti out of the tray.
func celebrate(colors: PackedColorArray) -> void:
	_confetti.burst(tray_space(), colors)


func tray_space() -> Rect2:
	return _tray_space.get_global_rect()


func _build_total() -> Control:
	_total_paper.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_total_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_total_paper.custom_minimum_size.y = 128
	var row := YatziUi.row(26)
	_total_paper.add_child(row)
	row.add_child(_total)
	var texts := YatziUi.column(0)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(texts)
	for l: Label in [_round, _best]:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.add_theme_font_size_override(&"font_size", 34)
		texts.add_child(l)
	return _total_paper


func _count_to(total: int) -> void:
	if total == _shown_total:
		_total.text = str(total)
		return
	if _count_tween != null:
		_count_tween.kill()
	_count_tween = create_tween()
	_count_tween.tween_method(_show_total, _shown_total, total, 0.45)


func _show_total(value: int) -> void:
	_shown_total = value
	_total.text = str(value)


## Rows as high as the screen allows; the tray gets the rest.
func _size_sheet() -> void:
	var height := get_viewport().get_visible_rect().size.y
	sheet.custom_minimum_size.y = (
		clampf(height * 0.052, _ROW_HEIGHT.x, _ROW_HEIGHT.y) * ScoreSheet.LINES
		+ ScoreSheet.BINDING
		+ ScoreSheet.FOOT
	)
	for part: Control in [result, turn]:
		part.custom_minimum_size.y = sheet.custom_minimum_size.y + _BUTTON_HEIGHT + 18.0


func _report_tray_space() -> void:
	tray_space_changed.emit(tray_space())
