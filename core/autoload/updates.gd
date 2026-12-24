class_name UpdatesService
extends Node
## Keeps a sideload build up to date by itself (ADR 0006). Use the `Updates` autoload.
##
## At the start of the app, and when it comes back to the foreground, it looks for a newer build
## and downloads it. The player only has to say yes: the menu shows the update once
## [method is_ready_to_install], and [method install] opens Android's installer (Android always
## asks before it installs an app that is not from a store). The setting
## [constant SettingsService.AUTOMATIC_UPDATES] switches this off; the settings screen's
## [UpdateSection] uses the same [member updater], so looking by hand always works.
## Builds that CI didn't publish do nothing here ([method AppUpdater.is_supported]).

## A new build is downloaded and verified (true), or no longer (false).
signal ready_to_install_changed(is_ready: bool)

## Shortest time between two automatic checks.
const MIN_INTERVAL_MSEC := 15 * 60 * 1000

## Injected in tests; otherwise the autoloads are used.
var settings: SettingsService
var event_bus: EventBusService
## Does the work. Injected in tests; otherwise the service creates its own.
var updater: AppUpdater
## Tests shorten it.
var min_interval_msec := MIN_INTERVAL_MSEC

var _last_look := -1
var _was_ready := false


func _ready() -> void:
	# A download goes on while the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	if settings == null:
		settings = get_node_or_null(^"/root/Settings") as SettingsService
	if event_bus == null:
		event_bus = get_node_or_null(^"/root/EventBus") as EventBusService
	if updater == null:
		updater = AppUpdater.new()
	add_child(updater)
	updater.state_changed.connect(_on_state_changed)
	if settings != null:
		settings.changed.connect(_on_setting_changed)
	if event_bus != null:
		event_bus.app_resumed.connect(look)
	look()


## Whether a new build is downloaded and only waits for the player.
func is_ready_to_install() -> bool:
	return updater != null and updater.state == AppUpdater.State.READY


## Opens Android's installer for the downloaded build.
func install() -> Error:
	return updater.install()


## Looks for a new build, unless that is switched off, was done just now, or one is waiting.
func look() -> void:
	if not _is_automatic() or updater.is_busy() or is_ready_to_install():
		return
	if updater.state == AppUpdater.State.AVAILABLE:
		updater.download()
		return
	var now := Time.get_ticks_msec()
	if _last_look >= 0 and now - _last_look < min_interval_msec:
		return
	_last_look = now
	updater.check()


func _is_automatic() -> bool:
	var is_on := settings == null or settings.get_value(SettingsService.AUTOMATIC_UPDATES) as bool
	return is_on and updater.is_supported()


func _on_state_changed(state: AppUpdater.State) -> void:
	if state == AppUpdater.State.AVAILABLE and _is_automatic():
		updater.download()
	if is_ready_to_install() != _was_ready:
		_was_ready = is_ready_to_install()
		ready_to_install_changed.emit(_was_ready)


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	if key == SettingsService.AUTOMATIC_UPDATES:
		look()
