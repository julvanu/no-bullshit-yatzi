class_name FakeUpdater
extends AppUpdater
## An updater without network, for tests: counts the checks and downloads it was asked for, and
## [method publish] and [method finish_download] play the server's part.

const URL := "https://github.com/me/game/releases/latest/download/latest.json"
const APK_BYTES := "not really an apk"

var checks := 0
var downloads := 0


static func create(folder: String, on: PlatformService) -> FakeUpdater:
	var updater := FakeUpdater.new()
	updater.platform = on
	updater.current_build = 1
	updater.manifest_url = URL
	updater.download_dir = folder
	return updater


func check() -> void:
	checks += 1


func download() -> void:
	downloads += 1


## The server answers a check: [param build] is the newest one.
func publish(build: int) -> void:
	var fields := {
		"build": build,
		"version": "0.%d.0" % build,
		"apk_url": "https://github.com/me/game/releases/download/v%d/game.apk" % build,
		"sha256": APK_BYTES.sha256_text(),
		"size": APK_BYTES.length(),
	}
	apply_manifest_response(
		HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify(fields).to_utf8_buffer()
	)


## The download of the published build arrives completely.
func finish_download() -> void:
	apk_path = download_dir.path_join("update-%d.apk" % manifest.build)
	var file := FileAccess.open(apk_path, FileAccess.WRITE)
	file.store_string(APK_BYTES)
	file.close()
	await apply_download_result(HTTPRequest.RESULT_SUCCESS, 200)
