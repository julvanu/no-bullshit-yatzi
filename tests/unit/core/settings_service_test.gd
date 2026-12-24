extends GdUnitTestSuite

const CUSTOM_KEY := &"game/difficulty"

var _dir: String


func before_test() -> void:
	_dir = create_temp_dir("settings_test/%d" % Time.get_ticks_usec())


func _make() -> SettingsService:
	var settings := SettingsService.new()
	settings.file_path = _dir.path_join("settings.cfg")
	settings.apply_to_engine = false
	settings.admin_password_sha256 = "open sesame".sha256_text()
	add_child(settings)
	return auto_free(settings)


func test_returns_defaults_without_file() -> void:
	var settings := _make()
	assert_float(settings.get_value(SettingsService.MUSIC_VOLUME) as float).is_equal(0.8)
	assert_bool(settings.get_value(SettingsService.VIBRATION) as bool).is_true()
	assert_str(settings.get_value(SettingsService.LOCALE) as String).is_empty()


func test_values_survive_save_and_reload() -> void:
	var settings := _make()
	settings.set_value(SettingsService.MUSIC_VOLUME, 0.3)
	settings.set_value(SettingsService.LOCALE, "de")
	assert_int(settings.save_to_disk()).is_equal(OK)
	var reloaded := _make()
	assert_float(reloaded.get_value(SettingsService.MUSIC_VOLUME) as float).is_equal_approx(
		0.3, 0.0001
	)
	assert_str(reloaded.get_value(SettingsService.LOCALE) as String).is_equal("de")


func test_int_is_accepted_for_float_setting() -> void:
	var settings := _make()
	assert_bool(settings.set_value(SettingsService.SFX_VOLUME, 0)).is_true()
	assert_int(typeof(settings.get_value(SettingsService.SFX_VOLUME))).is_equal(TYPE_FLOAT)


func test_wrong_type_and_unknown_key_are_rejected() -> void:
	var settings := _make()
	assert_bool(settings.set_value(SettingsService.VIBRATION, "yes")).is_false()
	assert_bool(settings.get_value(SettingsService.VIBRATION) as bool).is_true()
	assert_bool(settings.set_value(&"nope/missing", 1)).is_false()


func test_changed_is_emitted_only_for_real_changes() -> void:
	var settings := _make()
	var changes: Array[StringName] = []
	settings.changed.connect(func(key: StringName, _value: Variant) -> void: changes.append(key))
	settings.set_value(SettingsService.SHOW_FPS, true)
	settings.set_value(SettingsService.SHOW_FPS, true)
	assert_array(changes).is_equal([SettingsService.SHOW_FPS])


func test_reset_to_defaults_restores_values() -> void:
	var settings := _make()
	settings.set_value(SettingsService.MAX_FPS, 30)
	settings.reset_to_defaults()
	assert_int(settings.get_value(SettingsService.MAX_FPS) as int).is_equal(60)


func test_games_can_register_their_own_settings() -> void:
	var settings := _make()
	settings.register(CUSTOM_KEY, 1)
	assert_bool(settings.set_value(CUSTOM_KEY, 3)).is_true()
	settings.save_to_disk()
	var reloaded := _make()
	reloaded.register(CUSTOM_KEY, 1)
	reloaded.load_from_disk()
	assert_int(reloaded.get_value(CUSTOM_KEY) as int).is_equal(3)


func test_key_registered_after_loading_keeps_stored_value() -> void:
	var settings := _make()
	settings.register(CUSTOM_KEY, 1)
	settings.set_value(CUSTOM_KEY, 3)
	settings.save_to_disk()
	var reloaded := _make()  # loads before the game registers its key
	reloaded.set_value(SettingsService.VIBRATION, false)
	reloaded.save_to_disk()  # must not drop the not yet registered value
	reloaded.register(CUSTOM_KEY, 1)
	assert_int(reloaded.get_value(CUSTOM_KEY) as int).is_equal(3)
	var third := _make()
	third.register(CUSTOM_KEY, 1)
	assert_int(third.get_value(CUSTOM_KEY) as int).is_equal(3)


func test_damaged_file_falls_back_to_defaults() -> void:
	var file := FileAccess.open(_dir.path_join("settings.cfg"), FileAccess.WRITE)
	file.store_string("this is [ not a config")
	file.close()
	var settings := _make()
	assert_float(settings.get_value(SettingsService.MASTER_VOLUME) as float).is_equal(1.0)


func test_flush_saves_pending_changes() -> void:
	var settings := _make()
	settings.set_value(SettingsService.VIBRATION, false)
	settings.flush()
	assert_bool(FileAccess.file_exists(settings.file_path)).is_true()


func test_resolve_locale() -> void:
	assert_str(SettingsService.resolve_locale("de")).is_equal("de")
	assert_str(SettingsService.resolve_locale("")).is_not_empty()


func test_admin_mode_needs_the_password() -> void:
	var settings := _make()
	assert_bool(settings.is_admin_mode()).is_false()
	assert_bool(settings.enable_admin_mode("")).is_false()
	assert_bool(settings.enable_admin_mode("Open sesame")).is_false()
	assert_bool(settings.enable_admin_mode("wrong")).is_false()
	assert_bool(settings.is_admin_mode()).is_false()
	assert_bool(settings.enable_admin_mode("open sesame")).is_true()
	assert_bool(settings.is_admin_mode()).is_true()
	settings.set_value(SettingsService.ADMIN_MODE, false)
	assert_bool(settings.is_admin_mode()).is_false()


func test_without_a_password_there_is_no_admin_mode() -> void:
	var settings := _make()
	settings.admin_password_sha256 = ""
	assert_bool(settings.has_admin_mode()).is_false()
	assert_bool(settings.enable_admin_mode("")).is_false()
	assert_bool(settings.enable_admin_mode("open sesame")).is_false()
	var section: AdminModeSection = auto_free(AdminModeSection.new())
	section.settings = settings
	add_child(section)
	assert_bool(section.visible).is_false()


func test_admin_mode_is_saved() -> void:
	var settings := _make()
	settings.enable_admin_mode("open sesame")
	settings.save_to_disk()
	assert_bool(_make().is_admin_mode()).is_true()
