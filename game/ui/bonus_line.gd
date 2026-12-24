class_name BonusLine
extends Control
## The last line of the upper section: how far it is to the bonus.

var palette: TablePalette

var _sum := 0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_EXPAND_FILL


func _draw() -> void:
	if palette == null:
		return
	var font := get_theme_default_font()
	var middle := size.y * 0.5
	var reached := _sum >= YatziRules.BONUS_FROM
	var bar := Rect2(20, middle + 14, size.x - 40, 12)
	draw_rect(bar, Color(palette.ink, 0.16))
	bar.size.x *= clampf(float(_sum) / YatziRules.BONUS_FROM, 0.0, 1.0)
	draw_rect(bar, palette.accent)
	var label := tr("FIELD_BONUS") % YatziRules.BONUS
	draw_string(font, Vector2(20, middle), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, palette.ink)
	var state := "%d/%d" % [_sum, YatziRules.BONUS_FROM]
	draw_string(
		font,
		Vector2(20, middle),
		state,
		HORIZONTAL_ALIGNMENT_RIGHT,
		size.x - 40,
		34,
		palette.accent if reached else palette.ink
	)


func show_sum(sum: int) -> void:
	_sum = sum
	queue_redraw()
