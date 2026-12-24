class_name ThemeBuilder
extends RefCounted
## Builds the project theme from [DesignTokens]. Don't edit ui/theme/theme.tres and
## theme_light.tres by hand: change the tokens (or this builder) and run `tools/build_theme.sh`.
## [br]Type variations for [member Control.theme_type_variation]:
## [code]TitleLabel[/code], [code]HeadingLabel[/code], [code]MutedLabel[/code],
## [code]PrimaryButton[/code], [code]SecondaryButton[/code], [code]CardPanel[/code].

const TITLE_LABEL := &"TitleLabel"
const HEADING_LABEL := &"HeadingLabel"
const MUTED_LABEL := &"MutedLabel"
const PRIMARY_BUTTON := &"PrimaryButton"
const SECONDARY_BUTTON := &"SecondaryButton"
## The button of a dropdown ([SettingOption]): shows the chosen value in regular body text.
const DROPDOWN_BUTTON := &"DropdownButton"
const CARD_PANEL := &"CardPanel"
## Colors of the [GuideSpotlight]: [code]dim[/code] and [code]frame[/code].
const GUIDE_SPOTLIGHT := &"GuideSpotlight"
## Color behind every screen: [code]background[/code]. [ThemeSwitch] sets it when the look changes.
const APP_BACKGROUND := &"AppBackground"

## OpenType tag of the weight axis ("wght"). FontVariation ignores the string form of the tag.
const WEIGHT_AXIS := 0x77676874
const _BUTTON_STATES: PackedStringArray = ["normal", "hover", "pressed", "disabled"]


static func build(tokens: DesignTokens) -> Theme:
	var theme := Theme.new()
	var regular := _font(tokens.font, tokens.font_weight_regular)
	# The poster font has a single weight.
	var bold := _font(tokens.font_display, 400)
	theme.default_font = regular
	theme.default_font_size = tokens.font_size_body
	_labels(theme, tokens, bold)
	_buttons(theme, tokens, bold)
	_panels(theme, tokens)
	_range_controls(theme, tokens)
	_toggles(theme, tokens)
	_popups(theme, tokens)
	_text_input(theme, tokens)
	_containers(theme, tokens)
	theme.set_color(&"background", APP_BACKGROUND, tokens.color_background)
	theme.set_color(&"dim", GUIDE_SPOTLIGHT, tokens.color_dim)
	theme.set_color(&"frame", GUIDE_SPOTLIGHT, tokens.color_guide)
	return theme


static func _font(base: Font, weight: int) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = base
	font.variation_opentype = {WEIGHT_AXIS: weight}
	return font


static func _labels(theme: Theme, t: DesignTokens, bold: Font) -> void:
	theme.set_color(&"font_color", &"Label", t.color_text)
	for variation: StringName in [TITLE_LABEL, HEADING_LABEL, MUTED_LABEL]:
		theme.set_type_variation(variation, &"Label")
	theme.set_font(&"font", TITLE_LABEL, bold)
	theme.set_font_size(&"font_size", TITLE_LABEL, t.font_size_title)
	theme.set_font(&"font", HEADING_LABEL, bold)
	theme.set_font_size(&"font_size", HEADING_LABEL, t.font_size_heading)
	theme.set_font_size(&"font_size", MUTED_LABEL, t.font_size_small)
	theme.set_color(&"font_color", MUTED_LABEL, t.color_text_muted)


static func _buttons(theme: Theme, t: DesignTokens, bold: Font) -> void:
	_button_type(theme, t, &"Button", t.color_surface_raised, t.color_text, false)
	theme.set_type_variation(PRIMARY_BUTTON, &"Button")
	_button_type(theme, t, PRIMARY_BUTTON, t.color_primary, t.color_on_primary, false)
	theme.set_font(&"font", PRIMARY_BUTTON, bold)
	theme.set_type_variation(SECONDARY_BUTTON, &"Button")
	_button_type(theme, t, SECONDARY_BUTTON, Color.TRANSPARENT, t.color_text, true)
	theme.set_font(&"font", &"Button", bold)
	theme.set_font_size(&"font_size", &"Button", t.font_size_button)
	theme.set_constant(&"h_separation", &"Button", _half(t.spacing))


static func _button_type(
	theme: Theme, t: DesignTokens, type: StringName, fill: Color, text: Color, outlined: bool
) -> void:
	var fills: Array[Color] = [fill, fill.lightened(0.08), fill.darkened(0.15), fill]
	if fill.a == 0.0:
		fills = [fill, Color(t.color_text, 0.06), Color(t.color_text, 0.12), fill]
	for i in _BUTTON_STATES.size():
		var box := _box(fills[i], t.corner_radius)
		_set_padding(box, t.button_padding_h, _button_padding_v(t))
		if outlined:
			_set_border(box, 3, t.color_outline)
		if _BUTTON_STATES[i] == "disabled":
			box.bg_color = Color(fills[i], fills[i].a * 0.4)
		theme.set_stylebox(_BUTTON_STATES[i], type, box)
	var focus := _box(Color.TRANSPARENT, t.corner_radius + 6)
	_set_border(focus, 6, t.color_primary if type != PRIMARY_BUTTON else t.color_text)
	focus.expand_margin_left = 6
	focus.expand_margin_right = 6
	focus.expand_margin_top = 6
	focus.expand_margin_bottom = 6
	theme.set_stylebox(&"focus", type, focus)
	for color_name: StringName in [
		&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"
	]:
		theme.set_color(color_name, type, text)
	theme.set_color(&"font_hover_pressed_color", type, text)
	theme.set_color(&"font_disabled_color", type, Color(text, 0.4))
	for color_name: StringName in [
		&"icon_normal_color",
		&"icon_hover_color",
		&"icon_pressed_color",
		&"icon_hover_pressed_color",
		&"icon_focus_color",
	]:
		theme.set_color(color_name, type, text)
	theme.set_color(&"icon_disabled_color", type, Color(text, 0.4))


static func _panels(theme: Theme, t: DesignTokens) -> void:
	var panel := _box(t.color_surface, t.corner_radius)
	_set_padding(panel, t.spacing, t.spacing)
	theme.set_stylebox(&"panel", &"PanelContainer", panel)
	theme.set_stylebox(&"panel", &"Panel", panel)
	theme.set_type_variation(CARD_PANEL, &"PanelContainer")
	var card := _box(t.color_surface, t.corner_radius)
	_set_padding(card, t.spacing * 2, t.spacing * 2)
	_set_border(card, 2, t.color_outline)
	card.shadow_color = Color(0, 0, 0, 0.35)
	card.shadow_size = 24
	card.shadow_offset = Vector2(0, 8)
	theme.set_stylebox(&"panel", CARD_PANEL, card)


static func _range_controls(theme: Theme, t: DesignTokens) -> void:
	var track_radius := 8
	var progress_bg := _box(Color(t.color_text, 0.12), track_radius)
	theme.set_stylebox(&"background", &"ProgressBar", progress_bg)
	theme.set_stylebox(&"fill", &"ProgressBar", _box(t.color_primary, track_radius))
	theme.set_color(&"font_color", &"ProgressBar", t.color_text)
	theme.set_font_size(&"font_size", &"ProgressBar", t.font_size_small)

	var track := _box(Color(t.color_text, 0.16), track_radius)
	track.content_margin_top = 8
	track.content_margin_bottom = 8
	theme.set_stylebox(&"slider", &"HSlider", track)
	var filled := _box(t.color_primary, track_radius)
	theme.set_stylebox(&"grabber_area", &"HSlider", filled)
	theme.set_stylebox(&"grabber_area_highlight", &"HSlider", filled)
	var knob := _svg(_circle_svg(56, t.color_text))
	theme.set_icon(&"grabber", &"HSlider", knob)
	theme.set_icon(&"grabber_highlight", &"HSlider", knob)
	theme.set_icon(&"grabber_disabled", &"HSlider", _svg(_circle_svg(56, t.color_text_muted)))
	theme.set_constant(&"center_grabber", &"HSlider", 0)
	theme.set_constant(&"grabber_offset", &"HSlider", 0)


static func _toggles(theme: Theme, t: DesignTokens) -> void:
	var on := _svg(_switch_svg(t.color_primary, t.color_on_primary, true))
	var off := _svg(_switch_svg(Color(t.color_text, 0.2), t.color_text, false))
	theme.set_icon(&"checked", &"CheckButton", on)
	theme.set_icon(&"unchecked", &"CheckButton", off)
	theme.set_icon(&"checked_disabled", &"CheckButton", on)
	theme.set_icon(&"unchecked_disabled", &"CheckButton", off)
	var flat := StyleBoxEmpty.new()
	_set_padding(flat, 0, _button_padding_v(t))
	for state in _BUTTON_STATES:
		theme.set_stylebox(state, &"CheckButton", flat)
	theme.set_stylebox(&"hover_pressed", &"CheckButton", flat)
	theme.set_stylebox(&"focus", &"CheckButton", StyleBoxEmpty.new())
	theme.set_font(&"font", &"CheckButton", theme.default_font)
	theme.set_font_size(&"font_size", &"CheckButton", t.font_size_body)
	for color_name: StringName in [
		&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color"
	]:
		theme.set_color(color_name, &"CheckButton", t.color_text)


static func _popups(theme: Theme, t: DesignTokens) -> void:
	var panel := _box(t.color_surface_raised, _half(t.corner_radius))
	_set_padding(panel, _half(t.spacing), _half(t.spacing))
	theme.set_stylebox(&"panel", &"PopupMenu", panel)
	var hover := _box(Color(t.color_primary, 0.25), _half(t.corner_radius))
	theme.set_stylebox(&"hover", &"PopupMenu", hover)
	theme.set_font_size(&"font_size", &"PopupMenu", t.font_size_body)
	theme.set_color(&"font_color", &"PopupMenu", t.color_text)
	theme.set_color(&"font_hover_color", &"PopupMenu", t.color_text)
	theme.set_constant(&"v_separation", &"PopupMenu", t.spacing)
	theme.set_constant(&"item_start_padding", &"PopupMenu", t.spacing)
	theme.set_constant(&"item_end_padding", &"PopupMenu", t.spacing)
	theme.set_icon(&"arrow", &"OptionButton", _svg(_chevron_svg(t.color_text)))
	theme.set_type_variation(DROPDOWN_BUTTON, &"Button")
	theme.set_font(&"font", DROPDOWN_BUTTON, theme.default_font)
	theme.set_font_size(&"font_size", DROPDOWN_BUTTON, t.font_size_body)
	theme.set_constant(&"arrow_margin", &"OptionButton", t.spacing)


static func _text_input(theme: Theme, t: DesignTokens) -> void:
	var normal := _box(t.color_surface_raised, _half(t.corner_radius))
	_set_padding(normal, t.spacing, _button_padding_v(t))
	var focus := _box(Color.TRANSPARENT, _half(t.corner_radius))
	_set_border(focus, 4, t.color_primary)
	theme.set_stylebox(&"normal", &"LineEdit", normal)
	theme.set_stylebox(&"focus", &"LineEdit", focus)
	theme.set_stylebox(&"read_only", &"LineEdit", normal)
	theme.set_color(&"font_color", &"LineEdit", t.color_text)
	theme.set_color(&"font_placeholder_color", &"LineEdit", t.color_text_muted)
	theme.set_color(&"caret_color", &"LineEdit", t.color_primary)
	theme.set_color(&"selection_color", &"LineEdit", Color(t.color_primary, 0.35))


static func _containers(theme: Theme, t: DesignTokens) -> void:
	theme.set_constant(&"separation", &"VBoxContainer", t.spacing)
	theme.set_constant(&"separation", &"HBoxContainer", t.spacing)
	theme.set_constant(&"h_separation", &"GridContainer", t.spacing)
	theme.set_constant(&"v_separation", &"GridContainer", t.spacing)
	var bar := _box(Color(t.color_text, 0.25), 4)
	bar.content_margin_left = 8
	bar.content_margin_right = 8
	var empty := StyleBoxEmpty.new()
	theme.set_stylebox(&"scroll", &"VScrollBar", empty)
	theme.set_stylebox(&"grabber", &"VScrollBar", bar)
	theme.set_stylebox(&"grabber_highlight", &"VScrollBar", bar)
	theme.set_stylebox(&"grabber_pressed", &"VScrollBar", bar)


static func _button_padding_v(t: DesignTokens) -> int:
	# Content margin that makes a one-line button at least `touch_target` high.
	var line_height := roundi(t.font_size_button * 1.25)
	return maxi(_half(t.spacing), _half(t.touch_target - line_height))


static func _half(value: int) -> int:
	return floori(value / 2.0)


static func _box(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	return box


static func _set_padding(box: StyleBox, horizontal: int, vertical: int) -> void:
	box.content_margin_left = horizontal
	box.content_margin_right = horizontal
	box.content_margin_top = vertical
	box.content_margin_bottom = vertical


static func _set_border(box: StyleBoxFlat, width: int, color: Color) -> void:
	box.set_border_width_all(width)
	box.border_color = color


static func _svg(source: String) -> DPITexture:
	return DPITexture.create_from_string(source)


static func _circle_svg(size: int, color: Color) -> String:
	var r := size / 2.0
	return (
		'<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d">' % [size, size]
		+ '<circle cx="%s" cy="%s" r="%s" %s/></svg>' % [r, r, r - 1, _svg_fill(color)]
	)


static func _switch_svg(track: Color, knob: Color, on: bool) -> String:
	var knob_x := 74 if on else 30
	return (
		'<svg xmlns="http://www.w3.org/2000/svg" width="104" height="60">'
		+ '<rect x="1" y="1" width="102" height="58" rx="29" %s/>' % _svg_fill(track)
		+ '<circle cx="%d" cy="30" r="22" %s/></svg>' % [knob_x, _svg_fill(knob)]
	)


static func _chevron_svg(color: Color) -> String:
	return (
		'<svg xmlns="http://www.w3.org/2000/svg" width="40" height="40">'
		+ '<path d="M10 15 L20 25 L30 15" fill="none" stroke="#%s" ' % color.to_html(false)
		+ 'stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/></svg>'
	)


static func _svg_fill(color: Color) -> String:
	# SVG colors have no alpha digits; the alpha goes into fill-opacity.
	return 'fill="#%s" fill-opacity="%s"' % [color.to_html(false), snappedf(color.a, 0.001)]
