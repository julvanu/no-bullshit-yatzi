extends GdUnitTestSuite
## UpdateManifest accepts only complete manifests whose APK lives in the releases repository.

const MANIFEST_URL := "https://github.com/me/game-releases/releases/latest/download/latest.json"
const PREFIX := "https://github.com/me/game-releases/releases/download/"
const SHA := "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"


func _json(overrides: Dictionary = {}) -> String:
	var fields := {
		"build": 42,
		"version": "0.1.0",
		"apk_url": PREFIX + "v0.1.0-b42/game-0.1.0-b42.apk",
		"sha256": SHA,
		"size": 1234,
	}
	fields.merge(overrides, true)
	return JSON.stringify(fields)


func test_download_prefix_comes_from_manifest_url() -> void:
	assert_str(UpdateManifest.download_prefix(MANIFEST_URL)).is_equal(PREFIX)
	assert_str(UpdateManifest.download_prefix("http://github.com/a/b/releases/x")).is_empty()
	assert_str(UpdateManifest.download_prefix("https://example.com/releases/x")).is_empty()
	assert_str(UpdateManifest.download_prefix("")).is_empty()


func test_parses_a_valid_manifest() -> void:
	var manifest := UpdateManifest.parse(_json(), PREFIX)
	assert_object(manifest).is_not_null()
	assert_int(manifest.build).is_equal(42)
	assert_int(manifest.size).is_equal(1234)
	assert_str(manifest.version).is_equal("0.1.0")
	assert_str(manifest.sha256).is_equal(SHA)


func test_rejects_invalid_manifests() -> void:
	var bad: Array[String] = [
		"",
		"not json",
		"[1, 2]",
		_json({"build": 0}),
		_json({"build": 1.5}),
		_json({"build": "42"}),
		_json({"version": ""}),
		_json({"size": 0}),
		_json({"size": UpdateManifest.MAX_APK_BYTES + 1}),
		_json({"sha256": SHA.to_upper()}),
		_json({"sha256": "abc"}),
		_json({"apk_url": "https://evil.example/game.apk"}),
		_json({"apk_url": "https://github.com/me/other/releases/download/x/game.apk"}),
		_json({"apk_url": PREFIX + "../../other/game.apk"}),
		_json({"apk_url": PREFIX}),
	]
	for text in bad:
		assert_object(UpdateManifest.parse(text, PREFIX)).override_failure_message(text).is_null()


func test_rejects_everything_without_a_https_prefix() -> void:
	assert_object(UpdateManifest.parse(_json(), "")).is_null()
	assert_object(UpdateManifest.parse(_json(), "http://github.com/")).is_null()
