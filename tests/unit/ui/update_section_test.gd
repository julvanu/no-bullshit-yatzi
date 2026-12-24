extends GdUnitTestSuite
## The settings' update section: hidden where unsupported, walks through check → download →
## install, and shows the install hint only before the first install.

const SettingsPanelScene := preload("res://ui/components/settings/settings_panel.tscn")
const MANIFEST_URL := "https://github.com/me/game-releases/releases/latest/download/latest.json"
const PREFIX := "https://github.com/me/game-releases/releases/download/"
const APK_BYTES := "bytes"

var _settings: SettingsService
var _platform: FakePlatform
var _updater: AppUpdater


func before_test() -> void:
	var dir := create_temp_dir("update_section/%d" % Time.get_ticks_usec())
	_settings = auto_free(SettingsService.new())
	_settings.file_path = dir.path_join("settings.cfg")
	_settings.apply_to_engine = false
	add_child(_settings)
	_platform = auto_free(FakePlatform.new())
	_updater = auto_free(AppUpdater.new())
	_updater.platform = _platform
	_updater.current_build = 1
	_updater.manifest_url = MANIFEST_URL
	_updater.download_dir = dir


func _section() -> UpdateSection:
	var section: UpdateSection = auto_free(UpdateSection.new())
	section.updater = _updater
	section.settings = _settings
	add_child(section)
	return section


func _make_ready() -> void:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(APK_BYTES.to_utf8_buffer())
	var fields := {
		"build": 2,
		"version": "0.2.0",
		"apk_url": PREFIX + "v0.2.0-b2/game.apk",
		"sha256": context.finish().hex_encode(),
		"size": APK_BYTES.length(),
	}
	_updater.apply_manifest_response(
		HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify(fields).to_utf8_buffer()
	)
	_updater.apk_path = _updater.download_dir.path_join("update-2.apk")
	var file := FileAccess.open(_updater.apk_path, FileAccess.WRITE)
	file.store_string(APK_BYTES)
	file.close()
	await _updater.apply_download_result(HTTPRequest.RESULT_SUCCESS, 200)


func test_settings_panel_hides_updates_where_unsupported() -> void:
	var panel: SettingsPanel = auto_free(SettingsPanelScene.instantiate())
	panel.settings = _settings
	add_child(panel)
	var section: UpdateSection = panel.get_node("%UpdateSection")
	assert_bool(section.is_supported()).is_false()
	assert_bool(section.visible).is_false()


func test_shows_version_and_check_button() -> void:
	var section := _section()
	assert_bool(section.is_supported()).is_true()
	assert_str(section.version_label.text).contains("1")
	assert_str(section.action_button.text).is_equal(tr("UPDATE_CHECK"))
	assert_bool(section.progress_bar.visible).is_false()
	assert_bool(section.hint_label.visible).is_false()


func test_available_update_offers_download() -> void:
	var section := _section()
	var fields := {
		"build": 2,
		"version": "0.2.0",
		"apk_url": PREFIX + "v0.2.0-b2/game.apk",
		"sha256": "a".repeat(64),
		"size": 3 * 1024 * 1024,
	}
	_updater.apply_manifest_response(
		HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify(fields).to_utf8_buffer()
	)
	assert_str(section.status_label.text).contains("0.2.0")
	assert_str(section.action_button.text).contains("3.0")


func test_install_hint_shows_only_before_first_install() -> void:
	var section := _section()
	await _make_ready()
	assert_str(section.action_button.text).is_equal(tr("UPDATE_INSTALL"))
	assert_bool(section.hint_label.visible).is_true()
	section.press_action()
	assert_array(Array(_platform.installs)).has_size(1)
	assert_bool(_settings.get_value(UpdateSection.INSTALL_HINT_SEEN) as bool).is_true()
	assert_bool(section.hint_label.visible).is_false()


func test_failure_shows_the_reason_and_allows_retry() -> void:
	var section := _section()
	_updater.apply_manifest_response(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedByteArray())
	assert_str(section.status_label.text).is_equal(tr("UPDATE_ERROR_NETWORK"))
	assert_str(section.action_button.text).is_equal(tr("UPDATE_CHECK"))
	assert_bool(section.action_button.disabled).is_false()


func test_automatic_updates_can_be_switched_off() -> void:
	var section := _section()
	section.automatic_toggle.button_pressed = false
	assert_bool(_settings.get_value(SettingsService.AUTOMATIC_UPDATES) as bool).is_false()
