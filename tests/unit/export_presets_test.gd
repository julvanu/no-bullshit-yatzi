extends GdUnitTestSuite
## Guards the Android export presets: Play requirements, splash, icons, no secrets.

const PRESETS_PATH := "res://export_presets.cfg"
const APK := "Android APK"
const PLAY := "Android Play"

var _presets := {}


func before() -> void:
	var config := ConfigFile.new()
	assert_int(config.load(PRESETS_PATH)).is_equal(OK)
	for section in config.get_sections():
		if section.ends_with(".options"):
			continue
		var options := {}
		for key in config.get_section_keys(section + ".options"):
			options[key] = config.get_value(section + ".options", key)
		_presets[config.get_value(section, "name")] = {
			"preset": section, "options": options, "config": config
		}


func _option(preset: String, key: String) -> Variant:
	var options: Dictionary = _presets[preset]["options"]
	return options.get(key)


func _value(preset: String, key: String) -> Variant:
	var config: ConfigFile = _presets[preset]["config"]
	return config.get_value(_presets[preset]["preset"] as String, key)


func test_both_presets_exist() -> void:
	assert_bool(_presets.has(APK)).is_true()
	assert_bool(_presets.has(PLAY)).is_true()


func test_play_preset_builds_aab_for_target_sdk_36() -> void:
	assert_bool(_option(PLAY, "gradle_build/use_gradle_build") as bool).is_true()
	assert_int(_option(PLAY, "gradle_build/export_format") as int).is_equal(1)
	assert_str(_option(PLAY, "gradle_build/target_sdk") as String).is_equal("36")


func test_64_bit_and_shared_settings() -> void:
	for preset: String in [APK, PLAY]:
		assert_bool(_option(preset, "architectures/arm64-v8a") as bool).is_true()
		assert_bool(_option(preset, "permissions/vibrate") as bool).is_true()
		assert_bool(_option(preset, "splash_screen/disable_godot_boot_splash") as bool).is_true()
		assert_str(_value(preset, "exclude_filter") as String).contains("tests/*")
	assert_str(_option(APK, "package/unique_name") as String).is_equal(
		_option(PLAY, "package/unique_name") as String
	)


func test_icon_and_splash_files_exist() -> void:
	for preset: String in [APK, PLAY]:
		for key: String in [
			"launcher_icons/main_192x192",
			"launcher_icons/adaptive_foreground_432x432",
			"launcher_icons/adaptive_background_432x432",
			"launcher_icons/adaptive_monochrome_432x432",
			"splash_screen/icon",
		]:
			var path: String = _option(preset, key)
			assert_bool(ResourceLoader.exists(path)).override_failure_message(path).is_true()


func test_splash_matches_boot_background() -> void:
	var clear_color: Color = ProjectSettings.get_setting(
		"rendering/environment/defaults/default_clear_color"
	)
	for preset: String in [APK, PLAY]:
		var splash: Color = _option(preset, "splash_screen/background_color")
		assert_bool(splash.is_equal_approx(clear_color)).is_true()


func test_no_signing_secrets_committed() -> void:
	for preset: String in [APK, PLAY]:
		for key: String in [
			"keystore/debug",
			"keystore/debug_user",
			"keystore/debug_password",
			"keystore/release",
			"keystore/release_user",
			"keystore/release_password",
		]:
			assert_str(str(_option(preset, key))).override_failure_message(key).is_empty()


func test_only_the_sideload_apk_can_install_updates() -> void:
	# The APK preset is published to the releases repository and updates itself (ADR 0005).
	# Google Play forbids self-updating apps, so the Play preset must not ask for this.
	var install := "android.permission.REQUEST_INSTALL_PACKAGES"
	var apk_permissions: PackedStringArray = _option(APK, "permissions/custom_permissions")
	var play_permissions: PackedStringArray = _option(PLAY, "permissions/custom_permissions")
	assert_bool(_option(APK, "permissions/internet") as bool).is_true()
	assert_bool(apk_permissions.has(install)).is_true()
	assert_bool(play_permissions.has(install)).is_false()
