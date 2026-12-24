extends GdUnitTestSuite
## The setting rows show the stored value, write changes back and follow external changes.

const SettingsPanelScene := preload("res://ui/components/settings/settings_panel.tscn")

var _settings: SettingsService


func before_test() -> void:
	var dir := create_temp_dir("setting_rows/%d" % Time.get_ticks_usec())
	_settings = auto_free(SettingsService.new())
	_settings.file_path = dir.path_join("settings.cfg")
	_settings.apply_to_engine = false
	_settings.admin_password_sha256 = "open sesame".sha256_text()
	add_child(_settings)


func test_slider_shows_and_writes_value() -> void:
	var row: SettingSlider = auto_free(SettingSlider.new())
	row.key = SettingsService.MUSIC_VOLUME
	row.settings = _settings
	add_child(row)
	assert_float(row.slider.value).is_equal_approx(0.8, 0.001)
	row.slider.value = 0.25
	assert_float(_settings.get_value(SettingsService.MUSIC_VOLUME) as float).is_equal_approx(
		0.25, 0.001
	)
	_settings.set_value(SettingsService.MUSIC_VOLUME, 0.5)
	assert_float(row.slider.value).is_equal_approx(0.5, 0.001)


func test_toggle_shows_and_writes_value() -> void:
	var row: SettingToggle = auto_free(SettingToggle.new())
	row.key = SettingsService.VIBRATION
	row.settings = _settings
	add_child(row)
	assert_bool(row.button_pressed).is_true()
	row.button_pressed = false
	assert_bool(_settings.get_value(SettingsService.VIBRATION) as bool).is_false()
	_settings.set_value(SettingsService.VIBRATION, true)
	assert_bool(row.button_pressed).is_true()


func test_option_selects_and_writes_value() -> void:
	var row := _fps_row()
	assert_int(row.selected).is_equal(1)
	assert_str(row.button.text).is_equal("60")
	row.choose(2)
	assert_int(_settings.get_value(SettingsService.MAX_FPS) as int).is_equal(0)
	assert_int(row.selected).is_equal(2)


func test_option_opens_a_list_of_its_choices_when_tapped() -> void:
	# On phones, Godot's dropdown popup (a separate window) showed no choices: the row lists
	# them right below itself as normal buttons instead.
	var row := _fps_row()
	assert_bool(row.is_open()).is_false()
	row.button.pressed.emit()
	assert_bool(row.is_open()).is_true()
	var choices := row.choice_buttons()
	assert_int(choices.size()).is_equal(3)
	for i in choices.size():
		assert_bool(choices[i].is_visible_in_tree()).is_true()
		assert_str(choices[i].text).is_equal(row.labels[i])
		assert_float(choices[i].custom_minimum_size.y).is_greater_equal(128.0)
	choices[0].pressed.emit()
	assert_int(_settings.get_value(SettingsService.MAX_FPS) as int).is_equal(30)
	assert_bool(row.is_open()).is_false()
	assert_str(row.button.text).is_equal("30")


func test_option_uses_no_popup_window() -> void:
	var row := _fps_row()
	row.button.pressed.emit()
	assert_array(row.find_children("*", "Window", true, false)).is_empty()
	assert_array(row.find_children("*", "OptionButton", true, false)).is_empty()


func test_tapping_the_option_again_closes_its_list() -> void:
	var row := _fps_row()
	row.button.pressed.emit()
	row.button.pressed.emit()
	assert_bool(row.is_open()).is_false()


func test_panel_binds_rows_and_resets() -> void:
	var panel: SettingsPanel = SettingsPanelScene.instantiate()
	panel.settings = _settings
	auto_free(panel)
	add_child(panel)
	var sfx := panel.get_node(^"SfxVolume") as SettingSlider
	assert_object(sfx.settings).is_same(_settings)
	_settings.set_value(SettingsService.SFX_VOLUME, 0.1)
	assert_float(sfx.slider.value).is_equal_approx(0.1, 0.001)
	(panel.get_node(^"%ResetButton") as Button).pressed.emit()
	assert_float(_settings.get_value(SettingsService.SFX_VOLUME) as float).is_equal_approx(
		1.0, 0.001
	)
	assert_float(sfx.slider.value).is_equal_approx(1.0, 0.001)


func test_admin_section_asks_for_the_password() -> void:
	var section: AdminModeSection = auto_free(AdminModeSection.new())
	section.settings = _settings
	add_child(section)
	assert_bool(section.toggle.button_pressed).is_false()
	assert_bool(section.is_asking_password()).is_false()
	section.toggle.button_pressed = true
	# The switch stays off until the password is accepted.
	assert_bool(section.toggle.button_pressed).is_false()
	assert_bool(section.is_asking_password()).is_true()
	section.password_edit.text = "nope"
	section.submit_password()
	assert_bool(_settings.is_admin_mode()).is_false()
	assert_str(section.message).is_equal("SETTINGS_ADMIN_WRONG_PASSWORD")
	assert_bool(section.is_asking_password()).is_true()
	section.password_edit.text = "open sesame"
	section.password_edit.text_submitted.emit("open sesame")
	assert_bool(_settings.is_admin_mode()).is_true()
	assert_bool(section.toggle.button_pressed).is_true()
	assert_bool(section.is_asking_password()).is_false()
	assert_str(section.password_edit.text).is_empty()
	section.toggle.button_pressed = false
	assert_bool(_settings.is_admin_mode()).is_false()


func test_admin_section_follows_reset() -> void:
	var panel: SettingsPanel = SettingsPanelScene.instantiate()
	panel.settings = _settings
	auto_free(panel)
	add_child(panel)
	var section := panel.get_node(^"%AdminSection") as AdminModeSection
	_settings.enable_admin_mode("open sesame")
	assert_bool(section.toggle.button_pressed).is_true()
	(panel.get_node(^"%ResetButton") as Button).pressed.emit()
	assert_bool(_settings.is_admin_mode()).is_false()
	assert_bool(section.toggle.button_pressed).is_false()


func test_panel_shows_and_binds_the_games_own_rows() -> void:
	_settings.register(&"game/hints", true)
	var rows := VBoxContainer.new()
	var hints := SettingToggle.new()
	hints.name = "Hints"
	hints.key = &"game/hints"
	rows.add_child(hints)
	hints.owner = rows
	var packed := PackedScene.new()
	packed.pack(rows)
	rows.free()
	var panel := _panel(packed)
	var row := panel.find_child("Hints", true, false) as SettingToggle
	assert_object(row).is_not_null()
	assert_bool(row.is_visible_in_tree()).is_true()
	assert_object(row.settings).is_same(_settings)
	assert_bool(row.button_pressed).is_true()


func test_panel_without_game_rows_leaves_no_gap() -> void:
	var slot := _panel(null).get_node(^"%GameRows") as Control
	assert_bool(slot.visible).is_false()


func _panel(game_rows: PackedScene) -> SettingsPanel:
	var panel: SettingsPanel = SettingsPanelScene.instantiate()
	panel.settings = _settings
	panel.game_rows = game_rows
	auto_free(panel)
	add_child(panel)
	return panel


func test_option_for_an_unregistered_key_is_hidden() -> void:
	# A game-specific row (such as the music style) only shows when the game registers its key.
	var row: SettingOption = auto_free(SettingOption.new())
	row.key = &"game/not_registered"
	row.values = ["a", "b"]
	row.labels = ["A", "B"]
	row.settings = _settings
	add_child(row)
	assert_bool(row.visible).is_false()
	_settings.register(&"game/registered", "b")
	var shown: SettingOption = auto_free(SettingOption.new())
	shown.key = &"game/registered"
	shown.values = ["a", "b"]
	shown.labels = ["A", "B"]
	shown.settings = _settings
	add_child(shown)
	assert_bool(shown.visible).is_true()
	assert_int(shown.selected).is_equal(1)


func _fps_row() -> SettingOption:
	var row: SettingOption = auto_free(SettingOption.new())
	row.key = SettingsService.MAX_FPS
	row.values = [30, 60, 0]
	row.labels = ["30", "60", "SETTINGS_FPS_UNLIMITED"]
	row.settings = _settings
	add_child(row)
	return row
