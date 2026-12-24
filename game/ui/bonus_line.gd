class_name BonusLine
extends Control
## The last line of the upper section: how far it is to the bonus, hatched in pencil.

var palette: TablePalette

var _sum := 0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_EXPAND_FILL


func _draw() -> void:
	if palette == null:
		return
	var middle := size.y * 0.5
	var reached := _sum >= YatziRules.BONUS_FROM
	Ink.write(self, tr("FIELD_BONUS") % YatziRules.BONUS, Vector2(20, middle - 16), 42, palette.ink)
	var state := "%d/%d" % [_sum, YatziRules.BONUS_FROM]
	var left := size.x - 24.0 - Ink.width_of(state, 42)
	Ink.write(
		self, state, Vector2(left, middle - 16), 42, palette.accent if reached else palette.ink
	)
	var box := Rect2(20, middle + 12, size.x - 44, 20)
	var done := box.grow(-3.0)
	done.size.x *= clampf(float(_sum) / YatziRules.BONUS_FROM, 0.0, 1.0)
	if _sum > 0:
		Ink.hatch(self, done, palette.accent)
	Ink.outline(
		self,
		PackedVector2Array(
			[
				box.position,
				Vector2(box.end.x, box.position.y),
				box.end,
				Vector2(box.position.x, box.end.y)
			]
		),
		palette.ink,
		5,
		3.0
	)


func show_sum(sum: int) -> void:
	_sum = sum
	queue_redraw()
