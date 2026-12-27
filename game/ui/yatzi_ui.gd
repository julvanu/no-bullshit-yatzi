class_name YatziUi
extends UiKit
## [UiKit] in cut paper.

const DISPLAY_FONT := preload("res://ui/theme/fonts/gasoek/GasoekOne-Latin.ttf")


static func paper_button(text: String, fill: Color, ink: Color, paper_seed: int) -> AppButton:
	var b := button(text)
	dress_button(b, fill, ink, paper_seed)
	return b


## Turns a button into a piece of paper.
static func dress_button(b: Button, fill: Color, ink: Color, paper_seed: int) -> void:
	var states: Dictionary[StringName, Color] = {
		&"normal": fill,
		&"hover": fill.lightened(0.05),
		&"pressed": fill.darkened(0.10),
		&"hover_pressed": fill.darkened(0.10),
		&"disabled": fill,
	}
	for state in states:
		var paper := CutPaper.make(states[state], paper_seed)
		if state in [&"pressed", &"hover_pressed"]:
			paper.lift = 3.0
		b.add_theme_stylebox_override(state, paper)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(6)
	focus.border_color = ink
	focus.set_expand_margin_all(4)
	b.add_theme_stylebox_override(&"focus", focus)
	for item: StringName in [
		&"font_color",
		&"font_hover_color",
		&"font_pressed_color",
		&"font_hover_pressed_color",
		&"font_focus_color",
		&"icon_normal_color",
		&"icon_hover_color",
		&"icon_pressed_color",
		&"icon_focus_color",
	]:
		b.add_theme_color_override(item, ink)
	b.add_theme_color_override(&"font_disabled_color", Color(ink, 0.55))
	b.add_theme_font_override(&"font", DISPLAY_FONT)


static func paper_panel(fill: Color, paper_seed: int, padding := Vector2(36, 24)) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", CutPaper.make(fill, paper_seed, padding))
	return panel


static func recolor_panel(panel: PanelContainer, fill: Color) -> void:
	(panel.get_theme_stylebox(&"panel") as CutPaper).color = fill
	panel.queue_redraw()


## Text in the poster font.
static func display_label(text: String, font_size: int, translate := true) -> Label:
	var l := label(text, &"", translate)
	l.add_theme_font_override(&"font", DISPLAY_FONT)
	l.add_theme_font_size_override(&"font_size", font_size)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


## What the players are called: 1 and 2.
static func player_name(index: int) -> String:
	return TranslationServer.translate("PLAYER") % (index + 1)
