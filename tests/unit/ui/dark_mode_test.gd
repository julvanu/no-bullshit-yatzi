extends GdUnitTestSuite
## The "Dark mode" setting switches the whole app between the dark and the light look: every
## control, also below plain nodes and canvas layers, and the background.

const PauseOverlayScene := preload("res://ui/components/pause_overlay/pause_overlay.tscn")

var _settings: SettingsService


func before_test() -> void:
	_settings = auto_free(SettingsService.new())
	_settings.file_path = create_temp_dir("dark/%d" % Time.get_ticks_usec()) + "/settings.cfg"
	add_child(_settings)


func after_test() -> void:
	# The look is app-wide: leave the default one for the other suites.
	_settings.set_value(SettingsService.DARK_MODE, true)


func _use_dark_mode(on: bool) -> void:
	_settings.set_value(SettingsService.DARK_MODE, on)


func _text_luminance(control: Control) -> float:
	return control.get_theme_color(&"font_color").get_luminance()


func test_dark_is_the_default() -> void:
	assert_bool(_settings.get_value(SettingsService.DARK_MODE) as bool).is_true()
	var label: Label = auto_free(Label.new())
	add_child(label)
	assert_float(_text_luminance(label)).is_greater(0.8)


func test_controls_follow_the_setting_at_once() -> void:
	var label: Label = auto_free(Label.new())
	add_child(label)
	var dark := label.get_theme_color(&"font_color")
	_use_dark_mode(false)
	assert_float(_text_luminance(label)).is_less(0.2)
	_use_dark_mode(true)
	assert_that(label.get_theme_color(&"font_color")).is_equal(dark)


func test_the_background_follows_the_setting() -> void:
	var splash: Color = ProjectSettings.get_setting(
		"rendering/environment/defaults/default_clear_color"
	)
	_use_dark_mode(false)
	assert_float(RenderingServer.get_default_clear_color().get_luminance()).is_greater(0.8)
	_use_dark_mode(true)
	assert_str(RenderingServer.get_default_clear_color().to_html()).is_equal(splash.to_html())


func test_a_stored_light_look_is_shown_from_the_start() -> void:
	_use_dark_mode(false)
	_settings.flush()
	ThemeSwitch.apply(true)
	var restarted: SettingsService = auto_free(SettingsService.new())
	restarted.file_path = _settings.file_path
	add_child(restarted)
	var label: Label = auto_free(Label.new())
	add_child(label)
	assert_float(_text_luminance(label)).is_less(0.2)


func test_the_pause_menu_on_its_canvas_layer_follows() -> void:
	var overlay: Node = auto_free(PauseOverlayScene.instantiate())
	add_child(overlay)
	var card := overlay.find_child("Card", true, false) as Control
	_use_dark_mode(false)
	var surface := (card.get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color
	assert_float(surface.get_luminance()).is_greater(0.8)


func test_the_dropdown_arrow_follows() -> void:
	var row: SettingOption = auto_free(SettingOption.new())
	row.key = SettingsService.MAX_FPS
	row.values = [30, 60]
	row.labels = ["30", "60"]
	row.settings = _settings
	add_child(row)
	_use_dark_mode(false)
	var arrow := row.get_theme_icon(&"arrow", &"OptionButton")
	assert_str((row.button.icon as DPITexture).get_source()).is_equal(
		(arrow as DPITexture).get_source()
	)
	assert_str((arrow as DPITexture).get_source()).not_contains("f2f4f8")


func test_icons_keep_the_text_color_in_every_button_state() -> void:
	# White icon files (the pause button) would vanish on the light background otherwise.
	_use_dark_mode(false)
	var button: Button = auto_free(Button.new())
	button.theme_type_variation = ThemeBuilder.SECONDARY_BUTTON
	add_child(button)
	for state: StringName in [
		&"icon_normal_color",
		&"icon_hover_color",
		&"icon_pressed_color",
		&"icon_hover_pressed_color",
		&"icon_focus_color",
	]:
		var color := button.get_theme_color(state)
		assert_float(color.get_luminance()).override_failure_message(state).is_less(0.2)


func test_scene_fades_use_the_current_background() -> void:
	var router: SceneRouterService = auto_free(SceneRouterService.new())
	router.scene_parent = auto_free(Node.new())
	add_child(router.scene_parent)
	router.fade_duration = 0.0
	router.min_loading_screen_sec = 0.0
	add_child(router)
	_use_dark_mode(false)
	router.go_to(&"credits")
	while router.is_transitioning:
		await get_tree().process_frame
	var fade := router.find_child("Fade", true, false) as ColorRect
	assert_float(fade.color.get_luminance()).is_greater(0.8)


func test_the_loading_bar_is_visible_in_the_light_look() -> void:
	var screen: Node = auto_free(
		(load("res://ui/screens/loading/loading_screen.tscn") as PackedScene).instantiate()
	)
	add_child(screen)
	_use_dark_mode(false)
	var bar := screen.find_child("ProgressBar", true, false) as ProgressBar
	var track := (bar.get_theme_stylebox(&"background") as StyleBoxFlat).bg_color
	assert_float(track.get_luminance()).is_less(0.5)


func test_the_settings_have_a_switch_for_it() -> void:
	var packed: PackedScene = load("res://ui/components/settings/settings_panel.tscn")
	var panel: SettingsPanel = auto_free(packed.instantiate())
	panel.settings = _settings
	add_child(panel)
	var row := panel.get_node_or_null(^"DarkMode") as SettingToggle
	assert_object(row).is_not_null()
	if row == null:
		return
	assert_bool(row.button_pressed).is_true()
	row.button_pressed = false
	assert_bool(_settings.get_value(SettingsService.DARK_MODE) as bool).is_false()
