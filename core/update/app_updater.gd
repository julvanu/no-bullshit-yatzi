class_name AppUpdater
extends Node
## Checks for, downloads and installs new sideload builds of the game (Android only; ADR 0005).
##
## CI stamps every published APK with its build number and the URL of `latest.json` in the
## public `<repo>-releases` repository (project settings [constant BUILD_SETTING] and
## [constant MANIFEST_URL_SETTING]). Local and Play builds have neither, so
## [method is_supported] is false there and the settings screen hides the update section.
##
## Flow: [method check] → [constant State.AVAILABLE] → [method download] (verifies size and
## SHA-256) → [constant State.READY] → [method install] (Android's package installer; the app
## keeps its data because the update is signed with the same key).

## Emitted on every state change.
signal state_changed(state: State)

enum State { IDLE, CHECKING, UP_TO_DATE, AVAILABLE, DOWNLOADING, VERIFYING, READY, FAILED }

const BUILD_SETTING := "updates/build_number"
const MANIFEST_URL_SETTING := "updates/manifest_url"
const MANIFEST_TIMEOUT_SEC := 20.0
const DOWNLOAD_TIMEOUT_SEC := 900.0

## Build number of the running app; 0 for builds not published by CI.
var current_build := 0
## Where `latest.json` is published; "" for builds not published by CI.
var manifest_url := ""
## Folder for downloaded APKs. A finished download stays until it is installed, so that it isn't
## loaded again after a restart. Tests use a temporary folder.
var download_dir := "user://updates"
## Defaults to the `Platform` autoload; tests inject their own.
var platform: PlatformService
var state := State.IDLE
## The newest published build, once [method check] has succeeded.
var manifest: UpdateManifest
## Translation key that explains the last failure.
var error_key := ""
## Path of the downloaded and verified APK.
var apk_path := ""

var _request: HTTPRequest
var _computed_sha256 := ""


func _init() -> void:
	current_build = ProjectSettings.get_setting(BUILD_SETTING, 0) as int
	manifest_url = ProjectSettings.get_setting(MANIFEST_URL_SETTING, "") as String


func _ready() -> void:
	if platform == null:
		platform = get_node_or_null(^"/root/Platform") as PlatformService


## How the running version is shown to the player: "v0.2.0 (7)", without a build number "v0.2.0".
static func version_text(version: String, build: int) -> String:
	return "v%s (%d)" % [version, build] if build > 0 else "v%s" % version


## Whether this build can update itself: published by CI and running on Android.
func is_supported() -> bool:
	return (
		current_build > 0
		and UpdateManifest.download_prefix(manifest_url) != ""
		and platform != null
		and platform.can_install_apk()
	)


## Whether a request or verification is running.
func is_busy() -> bool:
	return state in [State.CHECKING, State.DOWNLOADING, State.VERIFYING]


## Downloads `latest.json` and compares its build with [member current_build].
func check() -> void:
	if is_busy():
		return
	_set_state(State.CHECKING)
	_request = _new_request(MANIFEST_TIMEOUT_SEC)
	_request.request_completed.connect(_on_manifest_completed)
	if _request.request(manifest_url) != OK:
		_end_request()
		_fail("UPDATE_ERROR_NETWORK")


## Applies the HTTP response for `latest.json`. Called by [method check]; public for tests.
func apply_manifest_response(result: int, response_code: int, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_fail("UPDATE_ERROR_NETWORK")
		return
	var parsed := UpdateManifest.parse(
		body.get_string_from_utf8(), UpdateManifest.download_prefix(manifest_url)
	)
	if parsed == null:
		_fail("UPDATE_ERROR_INVALID")
		return
	manifest = parsed
	var is_newer := parsed.build > current_build
	clear_downloads(_file_name() if is_newer else "")
	_set_state(State.AVAILABLE if is_newer else State.UP_TO_DATE)


## Downloads the APK of an available update, or takes the one that an earlier start downloaded.
func download() -> void:
	if state != State.AVAILABLE:
		return
	DirAccess.make_dir_recursive_absolute(download_dir)
	apk_path = download_dir.path_join(_file_name())
	if FileAccess.file_exists(apk_path) and FileAccess.get_size(apk_path) == manifest.size:
		apply_download_result(HTTPRequest.RESULT_SUCCESS, 200)
		return
	_set_state(State.DOWNLOADING)
	_request = _new_request(DOWNLOAD_TIMEOUT_SEC)
	_request.download_file = apk_path
	_request.body_size_limit = manifest.size
	_request.request_completed.connect(_on_download_completed)
	if _request.request(manifest.apk_url) != OK:
		_end_request()
		_fail("UPDATE_ERROR_NETWORK")


## Download progress from 0.0 to 1.0.
func get_progress() -> float:
	if state == State.DOWNLOADING and _request != null and manifest != null:
		return clampf(float(_request.get_downloaded_bytes()) / float(manifest.size), 0.0, 1.0)
	return 1.0 if state in [State.VERIFYING, State.READY] else 0.0


## Checks the finished download against the manifest. Called by [method download]; public
## for tests.
func apply_download_result(result: int, response_code: int) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_discard_download()
		_fail("UPDATE_ERROR_NETWORK")
		return
	_set_state(State.VERIFYING)
	_computed_sha256 = ""
	var task := WorkerThreadPool.add_task(_hash_download)
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	var file_size := FileAccess.get_size(apk_path)
	if file_size != manifest.size or _computed_sha256 != manifest.sha256:
		_discard_download()
		_fail("UPDATE_ERROR_CORRUPT")
		return
	_set_state(State.READY)


## Opens Android's installer for the verified APK. The state stays READY, so the player can
## try again after cancelling the installer.
func install() -> Error:
	if state != State.READY or platform == null:
		return ERR_UNAVAILABLE
	var err := platform.install_apk(apk_path)
	if err != OK:
		_fail("UPDATE_ERROR_INSTALL")
	return err


## Deletes downloaded APKs (installed or outdated ones), except for the file [param keep].
func clear_downloads(keep := "") -> void:
	var dir := DirAccess.open(download_dir)
	if dir == null:
		return
	for file_name in dir.get_files():
		if file_name.get_extension() == "apk" and file_name != keep:
			dir.remove(file_name)


func _file_name() -> String:
	return "update-%d.apk" % manifest.build


func _new_request(timeout_sec: float) -> HTTPRequest:
	var request := HTTPRequest.new()
	request.timeout = timeout_sec
	request.use_threads = true
	add_child(request)
	return request


func _end_request() -> void:
	if _request != null:
		_request.queue_free()
		_request = null


func _hash_download() -> void:
	_computed_sha256 = FileAccess.get_sha256(apk_path)


func _discard_download() -> void:
	if apk_path != "" and FileAccess.file_exists(apk_path):
		DirAccess.remove_absolute(apk_path)


func _fail(key: String) -> void:
	error_key = key
	_set_state(State.FAILED)


func _set_state(new_state: State) -> void:
	state = new_state
	state_changed.emit(new_state)


func _on_manifest_completed(
	result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray
) -> void:
	_end_request()
	apply_manifest_response(result, response_code, body)


func _on_download_completed(
	result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray
) -> void:
	_end_request()
	await apply_download_result(result, response_code)
