extends GdUnitTestSuite
## AppUpdater: version check, download verification and install hand-over (no network).

const MANIFEST_URL := "https://github.com/me/game-releases/releases/latest/download/latest.json"
const PREFIX := "https://github.com/me/game-releases/releases/download/"
const APK_BYTES := "not really an apk, but bytes to hash"

var _platform: FakePlatform
var _updater: AppUpdater


func before_test() -> void:
	_platform = auto_free(FakePlatform.new())
	_updater = auto_free(AppUpdater.new())
	_updater.platform = _platform
	_updater.current_build = 41
	_updater.manifest_url = MANIFEST_URL
	_updater.download_dir = create_temp_dir("app_updater/%d" % Time.get_ticks_usec())
	add_child(_updater)


func _manifest_body(build: int, sha256: String, size: int) -> PackedByteArray:
	var fields := {
		"build": build,
		"version": "0.1.0",
		"apk_url": PREFIX + "v0.1.0-b%d/game.apk" % build,
		"sha256": sha256,
		"size": size,
	}
	return JSON.stringify(fields).to_utf8_buffer()


func _apk_sha256() -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(APK_BYTES.to_utf8_buffer())
	return context.finish().hex_encode()


## Simulates a finished download of APK_BYTES for an available build.
func _download(build: int, sha256: String) -> void:
	_updater.apply_manifest_response(
		HTTPRequest.RESULT_SUCCESS, 200, _manifest_body(build, sha256, APK_BYTES.length())
	)
	_updater.apk_path = _updater.download_dir.path_join("update-%d.apk" % build)
	var file := FileAccess.open(_updater.apk_path, FileAccess.WRITE)
	file.store_string(APK_BYTES)
	file.close()
	await _updater.apply_download_result(HTTPRequest.RESULT_SUCCESS, 200)


func test_supported_only_for_published_builds_on_capable_devices() -> void:
	assert_bool(_updater.is_supported()).is_true()
	_updater.current_build = 0
	assert_bool(_updater.is_supported()).is_false()
	_updater.current_build = 41
	_updater.manifest_url = ""
	assert_bool(_updater.is_supported()).is_false()
	_updater.manifest_url = MANIFEST_URL
	_updater.platform = auto_free(PlatformService.new())
	assert_bool(_updater.is_supported()).is_false()


func test_project_builds_are_not_published_builds() -> void:
	var fresh: AppUpdater = auto_free(AppUpdater.new())
	assert_int(fresh.current_build).is_equal(0)
	assert_str(fresh.manifest_url).is_empty()


func test_newer_build_is_available() -> void:
	_updater.apply_manifest_response(
		HTTPRequest.RESULT_SUCCESS, 200, _manifest_body(42, _apk_sha256(), 10)
	)
	assert_int(_updater.state).is_equal(AppUpdater.State.AVAILABLE)
	assert_int(_updater.manifest.build).is_equal(42)


func test_same_or_older_build_is_up_to_date() -> void:
	for build: int in [41, 40]:
		_updater.apply_manifest_response(
			HTTPRequest.RESULT_SUCCESS, 200, _manifest_body(build, _apk_sha256(), 10)
		)
		assert_int(_updater.state).is_equal(AppUpdater.State.UP_TO_DATE)


func test_network_errors_and_bad_manifests_fail() -> void:
	_updater.apply_manifest_response(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedByteArray())
	assert_int(_updater.state).is_equal(AppUpdater.State.FAILED)
	assert_str(_updater.error_key).is_equal("UPDATE_ERROR_NETWORK")
	_updater.apply_manifest_response(HTTPRequest.RESULT_SUCCESS, 404, PackedByteArray())
	assert_str(_updater.error_key).is_equal("UPDATE_ERROR_NETWORK")
	_updater.apply_manifest_response(HTTPRequest.RESULT_SUCCESS, 200, "{}".to_utf8_buffer())
	assert_str(_updater.error_key).is_equal("UPDATE_ERROR_INVALID")


func test_verified_download_is_ready_and_installs() -> void:
	await _download(42, _apk_sha256())
	assert_int(_updater.state).is_equal(AppUpdater.State.READY)
	assert_float(_updater.get_progress()).is_equal(1.0)
	assert_int(_updater.install()).is_equal(OK)
	assert_array(Array(_platform.installs)).is_equal([_updater.apk_path])
	assert_int(_updater.state).is_equal(AppUpdater.State.READY)


func test_corrupt_download_is_deleted_and_never_installed() -> void:
	await _download(42, "0".repeat(64))
	assert_int(_updater.state).is_equal(AppUpdater.State.FAILED)
	assert_str(_updater.error_key).is_equal("UPDATE_ERROR_CORRUPT")
	assert_bool(FileAccess.file_exists(_updater.apk_path)).is_false()
	assert_int(_updater.install()).is_equal(ERR_UNAVAILABLE)
	assert_array(Array(_platform.installs)).is_empty()


func test_failed_installer_reports_an_error() -> void:
	await _download(42, _apk_sha256())
	_platform.install_result = FAILED
	assert_int(_updater.install()).is_equal(FAILED)
	assert_str(_updater.error_key).is_equal("UPDATE_ERROR_INSTALL")


func test_clear_downloads_removes_old_apks() -> void:
	await _download(42, _apk_sha256())
	_updater.clear_downloads()
	assert_bool(FileAccess.file_exists(_updater.apk_path)).is_false()


func test_state_changes_are_signalled() -> void:
	var states: Array[int] = []
	_updater.state_changed.connect(func(state: AppUpdater.State) -> void: states.append(state))
	await _download(42, _apk_sha256())
	assert_array(states).is_equal(
		[AppUpdater.State.AVAILABLE, AppUpdater.State.VERIFYING, AppUpdater.State.READY]
	)


func test_a_finished_download_is_used_again_after_a_restart() -> void:
	await _download(42, _apk_sha256())
	var restarted: AppUpdater = auto_free(AppUpdater.new())
	restarted.platform = _platform
	restarted.current_build = 41
	restarted.manifest_url = MANIFEST_URL
	restarted.download_dir = _updater.download_dir
	add_child(restarted)
	restarted.apply_manifest_response(
		HTTPRequest.RESULT_SUCCESS, 200, _manifest_body(42, _apk_sha256(), APK_BYTES.length())
	)
	restarted.download()
	# Verifying may already be done; loading it again would be DOWNLOADING.
	assert_int(restarted.state).is_not_equal(AppUpdater.State.DOWNLOADING)
	while restarted.is_busy():
		await get_tree().process_frame
	assert_int(restarted.state).is_equal(AppUpdater.State.READY)


func test_downloads_of_other_builds_are_deleted() -> void:
	await _download(42, _apk_sha256())
	var old := _updater.apk_path
	_updater.apply_manifest_response(
		HTTPRequest.RESULT_SUCCESS, 200, _manifest_body(43, _apk_sha256(), APK_BYTES.length())
	)
	assert_bool(FileAccess.file_exists(old)).is_false()


func test_version_text_names_the_build_if_there_is_one() -> void:
	assert_str(AppUpdater.version_text("0.2.0", 0)).is_equal("v0.2.0")
	assert_str(AppUpdater.version_text("0.2.0", 7)).is_equal("v0.2.0 (7)")
