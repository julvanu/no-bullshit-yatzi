extends GdUnitTestSuite

var _settings: SettingsService


func before_test() -> void:
	_settings = auto_free(SettingsService.new())
	_settings.file_path = create_temp_dir("debug_overlay/%d" % Time.get_ticks_usec()).path_join(
		"settings.cfg"
	)
	_settings.apply_to_engine = false
	add_child(_settings)


func _make() -> DebugOverlayService:
	var overlay: DebugOverlayService = auto_free(DebugOverlayService.new())
	overlay.settings = _settings
	overlay.force_enabled = true
	add_child(overlay)
	return overlay


func test_hidden_by_default() -> void:
	assert_bool(_make().visible).is_false()


func test_follows_setting() -> void:
	var overlay := _make()
	_settings.set_value(SettingsService.SHOW_FPS, true)
	assert_bool(overlay.visible).is_true()
	assert_str(overlay.get_text()).contains("FPS")
	_settings.set_value(SettingsService.SHOW_FPS, false)
	assert_bool(overlay.visible).is_false()


func test_format_stats() -> void:
	var text := DebugOverlayService.format_stats(59.6, 4.24, 12, 30.0, 48.4, 210)
	assert_str(text).is_equal("60 FPS  4.2 ms\n12 draw calls\nVRAM 30 MB  RAM 48 MB\n210 nodes")
