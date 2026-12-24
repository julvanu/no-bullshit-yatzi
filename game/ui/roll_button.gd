class_name RollButton
extends AppButton
## "Roll", with one pip for every roll that is left.

const _PIP := 13.0

var _left := 3
var _ink := Color.WHITE


func _draw() -> void:
	var text_size := get_theme_font(&"font").get_string_size(
		tr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size(&"font_size")
	)
	# Beside the text if there is room, otherwise below it.
	var side := (size.x - text_size.x) * 0.5
	for i in YatziRules.ROLLS:
		var at := Vector2(size.x - 44.0 - (YatziRules.ROLLS - 1 - i) * _PIP * 2.7, size.y * 0.5)
		if side < 150.0:
			at = Vector2(size.x * 0.5 + (i - 1) * _PIP * 2.7, size.y - 20.0)
		if i < _left:
			draw_circle(at, _PIP, _ink, true, -1.0, true)
		else:
			draw_circle(at, _PIP - 1.5, Color(_ink, 0.5), false, 3.0, true)


func dress(palette: TablePalette) -> void:
	YatziUi.dress_button(self, palette.button, palette.on_button, 5)
	add_theme_font_size_override(&"font_size", 58)
	_ink = palette.on_button
	queue_redraw()


func show_rolls(left: int) -> void:
	_left = left
	queue_redraw()
