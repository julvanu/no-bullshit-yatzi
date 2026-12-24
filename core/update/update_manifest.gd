class_name UpdateManifest
extends RefCounted
## Description of the newest sideload build, published by CI as `latest.json` in the game's
## public `<repo>-releases` GitHub repository (docs/RELEASE.md, ADR 0005). [method parse]
## accepts only complete manifests whose APK lives in that same releases repository.

## Largest APK the updater accepts, in bytes.
const MAX_APK_BYTES := 512 * 1024 * 1024
const _SHA256_PATTERN := "^[0-9a-f]{64}$"

## Build number of the published APK (its Android version code).
var build := 0
## Version name, for example "0.1.0".
var version := ""
## HTTPS download URL of the APK.
var apk_url := ""
## SHA-256 of the APK, lowercase hex.
var sha256 := ""
## Size of the APK in bytes.
var size := 0


## Parses [param text] (the JSON of `latest.json`). Returns null when a field is missing or
## invalid, or when [member apk_url] does not start with [param allowed_url_prefix].
static func parse(text: String, allowed_url_prefix: String) -> UpdateManifest:
	# A JSON instance reports syntax errors quietly; JSON.parse_string() would log them.
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return null
	var fields: Dictionary = json.data
	var manifest := UpdateManifest.new()
	manifest.build = _int_or_zero(fields.get("build"))
	manifest.size = _int_or_zero(fields.get("size"))
	manifest.version = _string_or_empty(fields.get("version"))
	manifest.apk_url = _string_or_empty(fields.get("apk_url"))
	manifest.sha256 = _string_or_empty(fields.get("sha256"))
	return manifest if manifest._is_valid(allowed_url_prefix) else null


## The URL prefix that APK downloads must have, derived from the manifest URL
## `https://github.com/<owner>/<repo>-releases/releases/latest/download/latest.json`.
## Returns "" for URLs that don't look like that.
static func download_prefix(manifest_url: String) -> String:
	if not manifest_url.begins_with("https://github.com/"):
		return ""
	var index := manifest_url.rfind("/releases/")
	if index < 0:
		return ""
	return manifest_url.substr(0, index) + "/releases/download/"


func _is_valid(allowed_url_prefix: String) -> bool:
	var sha_regex := RegEx.create_from_string(_SHA256_PATTERN)
	return (
		build > 0
		and version != ""
		and version.length() <= 64
		and size > 0
		and size <= MAX_APK_BYTES
		and sha_regex.search(sha256) != null
		and allowed_url_prefix.begins_with("https://")
		and apk_url.begins_with(allowed_url_prefix)
		and apk_url.length() > allowed_url_prefix.length()
		and not apk_url.contains("..")
		and not apk_url.contains(" ")
	)


static func _int_or_zero(value: Variant) -> int:
	if value is int:
		return value
	if value is float:
		var number: float = value
		if number == floorf(number) and number >= 0.0 and number < 9.0e15:
			return int(number)
	return 0


static func _string_or_empty(value: Variant) -> String:
	return value if value is String else ""
