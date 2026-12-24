extends GdUnitTestSuite
## The committed themes (dark and light) must match what ThemeBuilder makes from their tokens.
## If this fails, run tools/build_theme.sh and commit ui/theme/theme.tres and theme_light.tres.

const THEME_PATH := "res://ui/theme/theme.tres"
const TOKENS_PATH := "res://ui/theme/design_tokens.tres"
const LIGHT_THEME_PATH := "res://ui/theme/theme_light.tres"
const LIGHT_TOKENS_PATH := "res://ui/theme/design_tokens_light.tres"
## WCAG AA for normal text.
const MIN_CONTRAST := 4.5


func test_theme_is_the_project_theme() -> void:
	assert_str(str(ProjectSettings.get_setting("gui/theme/custom"))).is_equal(THEME_PATH)


func test_committed_themes_match_their_tokens() -> void:
	for paths: Array in [[THEME_PATH, TOKENS_PATH], [LIGHT_THEME_PATH, LIGHT_TOKENS_PATH]]:
		var committed: Theme = load(paths[0] as String)
		var built := ThemeBuilder.build(load(paths[1] as String) as DesignTokens)
		assert_array(_describe(committed)).is_equal(_describe(built))


func test_text_is_readable_in_both_looks() -> void:
	for path: String in [TOKENS_PATH, LIGHT_TOKENS_PATH]:
		var t: DesignTokens = load(path)
		for surface: Color in [t.color_background, t.color_surface, t.color_surface_raised]:
			for text: Color in [t.color_text, t.color_text_muted]:
				assert_float(_contrast(text, surface)).is_greater_equal(MIN_CONTRAST)
		assert_float(_contrast(t.color_on_primary, t.color_primary)).is_greater_equal(MIN_CONTRAST)


func test_both_looks_have_the_same_sizes() -> void:
	# Switching the look must not move anything.
	var dark: Theme = load(THEME_PATH)
	var light: Theme = load(LIGHT_THEME_PATH)
	assert_array(_describe_sizes(light)).is_equal(_describe_sizes(dark))


func test_variations_exist() -> void:
	var theme: Theme = load(THEME_PATH)
	for variation: StringName in [
		ThemeBuilder.TITLE_LABEL,
		ThemeBuilder.HEADING_LABEL,
		ThemeBuilder.MUTED_LABEL,
		ThemeBuilder.PRIMARY_BUTTON,
		ThemeBuilder.SECONDARY_BUTTON,
		ThemeBuilder.CARD_PANEL,
	]:
		assert_bool(theme.get_type_variation_base(variation) != &"").is_true()


func test_buttons_meet_touch_target() -> void:
	var tokens: DesignTokens = load(TOKENS_PATH)
	var theme: Theme = load(THEME_PATH)
	var box := theme.get_stylebox(&"normal", &"Button")
	var height := box.get_minimum_size().y + tokens.font_size_button * 1.2
	assert_float(height).is_greater_equal(tokens.touch_target * 0.95)


## WCAG contrast ratio of two opaque colors.
func _contrast(a: Color, b: Color) -> float:
	var light := a.srgb_to_linear().get_luminance()
	var dark := b.srgb_to_linear().get_luminance()
	return (maxf(light, dark) + 0.05) / (minf(light, dark) + 0.05)


## The lines of [method _describe] that decide the layout, without colors.
func _describe_sizes(theme: Theme) -> PackedStringArray:
	var lines := PackedStringArray()
	for line in _describe(theme):
		if line.begins_with("const ") or line.begins_with("size ") or line.begins_with("font "):
			lines.append(line)
	for type in theme.get_type_list():
		for item in theme.get_stylebox_list(type):
			lines.append(
				"%s/%s %s" % [type, item, theme.get_stylebox(item, type).get_minimum_size()]
			)
	return lines


## A comparable text summary of every item in the theme.
func _describe(theme: Theme) -> PackedStringArray:
	var lines := PackedStringArray()
	for type in theme.get_type_list():
		lines.append("variation %s <- %s" % [type, theme.get_type_variation_base(type)])
		for item in theme.get_color_list(type):
			lines.append("color %s/%s %s" % [type, item, theme.get_color(item, type)])
		for item in theme.get_constant_list(type):
			lines.append("const %s/%s %d" % [type, item, theme.get_constant(item, type)])
		for item in theme.get_font_size_list(type):
			lines.append("size %s/%s %d" % [type, item, theme.get_font_size(item, type)])
		for item in theme.get_stylebox_list(type):
			lines.append(
				"box %s/%s %s" % [type, item, _describe_box(theme.get_stylebox(item, type))]
			)
		for item in theme.get_icon_list(type):
			var icon := theme.get_icon(item, type) as DPITexture
			lines.append("icon %s/%s %s" % [type, item, icon.get_source() if icon != null else ""])
		for item in theme.get_font_list(type):
			var font := theme.get_font(item, type) as FontVariation
			var axes := str(font.variation_opentype) if font != null else ""
			lines.append("font %s/%s %s" % [type, item, axes])
	lines.sort()
	return lines


func _describe_box(box: StyleBox) -> String:
	var text := "%s %s" % [box.get_class(), box.get_minimum_size()]
	var flat := box as StyleBoxFlat
	if flat != null:
		text += " %s %s %d" % [flat.bg_color, flat.border_color, flat.border_width_left]
	return text
