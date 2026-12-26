class_name PlatformService
extends Node
## Device and OS integration: app lifecycle, Android back button, haptics, safe area.
## Use the `Platform` autoload. On desktop everything has a sensible fallback, so the app can
## be developed and tested on a PC.
##
## Lifecycle and back-button events are re-emitted on the `EventBus` autoload
## (app_paused, app_resumed, back_requested).
##
## Store, billing, game services, ads and analytics are not part of the template. Add them per
## game behind a small interface here (see docs/IMPLEMENTATION_PLAN.md, section 6).

## The least share of the screen's width and height that the safe area leaves free. Bars and
## notches never take more; a smaller safe area is a wrong report.
const MIN_SAFE_SHARE := 0.75

## Defaults to the `Settings` autoload (vibration on/off); tests inject their own.
var settings: SettingsService
## Defaults to the `EventBus` autoload; tests inject their own.
var event_bus: EventBusService


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if settings == null:
		settings = get_node_or_null(^"/root/Settings") as SettingsService
	if event_bus == null:
		event_bus = get_node_or_null(^"/root/EventBus") as EventBusService


func _notification(what: int) -> void:
	if event_bus == null:
		return
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			event_bus.app_paused.emit()
		NOTIFICATION_APPLICATION_RESUMED:
			event_bus.app_resumed.emit()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			event_bus.back_requested.emit()


func is_mobile() -> bool:
	return OS.has_feature("mobile")


func is_android() -> bool:
	return OS.has_feature("android")


func is_debug_build() -> bool:
	return OS.is_debug_build()


## Short haptic feedback. Does nothing on desktop or when vibration is off in the settings.
## [param amplitude] 0.0 to 1.0, or -1.0 for the device default.
func vibrate(duration_ms := 20, amplitude := -1.0) -> void:
	if not is_mobile():
		return
	if settings != null and not (settings.get_value(SettingsService.VIBRATION) as bool):
		return
	Input.vibrate_handheld(duration_ms, amplitude)


## The part of the viewport not covered by notches, rounded corners or system bars, in
## viewport (canvas) coordinates. Use it to keep UI out of cut-outs.
func get_safe_rect() -> Rect2:
	return compute_safe_rect(
		DisplayServer.get_display_safe_area(),
		DisplayServer.window_get_size(),
		get_viewport().get_visible_rect()
	)


## Opens a URL in the external browser.
func open_url(url: String) -> Error:
	return OS.shell_open(url)


## Whether this device can install APK files (sideload updates, [AppUpdater]): Android only.
func can_install_apk() -> bool:
	return is_android()


## Opens Android's package installer for the APK at [param path] (`user://` or absolute).
## Needs the REQUEST_INSTALL_PACKAGES permission (export preset "Android APK"); Android asks
## the player once to allow installs from this app. Returns ERR_UNAVAILABLE elsewhere.
func install_apk(path: String) -> Error:
	if not can_install_apk():
		return ERR_UNAVAILABLE
	# Godot passes absolute file paths to Android through its FileProvider, with the MIME type
	# of the file, so the package installer opens.
	return OS.shell_open(ProjectSettings.globalize_path(path))


## Maps the display safe area (screen pixels) into viewport coordinates. Returns
## [param visible_rect] when the safe area is unknown (desktop, headless). A width or height
## below [constant MIN_SAFE_SHARE] is ignored: a screen that is covered by a bar at its edge is
## better than one that is half empty.
static func compute_safe_rect(
	safe_area: Rect2i, window_size: Vector2i, visible_rect: Rect2
) -> Rect2:
	if safe_area.size.x <= 0 or safe_area.size.y <= 0 or window_size.x <= 0 or window_size.y <= 0:
		return visible_rect
	var scale := visible_rect.size / Vector2(window_size)
	var rect := Rect2(
		visible_rect.position + Vector2(safe_area.position) * scale, Vector2(safe_area.size) * scale
	)
	rect = rect.intersection(visible_rect)
	if rect.size.x < visible_rect.size.x * MIN_SAFE_SHARE:
		rect.position.x = visible_rect.position.x
		rect.size.x = visible_rect.size.x
	if rect.size.y < visible_rect.size.y * MIN_SAFE_SHARE:
		rect.position.y = visible_rect.position.y
		rect.size.y = visible_rect.size.y
	return rect


## Maps the on-screen keyboard's height (screen pixels, from
## [method DisplayServer.virtual_keyboard_get_height]) to the y where the keyboard starts in
## viewport coordinates. Returns the bottom of [param visible_rect] when no keyboard is shown.
static func compute_keyboard_top(
	keyboard_height: int, window_size: Vector2i, visible_rect: Rect2
) -> float:
	if keyboard_height <= 0 or window_size.y <= 0:
		return visible_rect.end.y
	var scale := visible_rect.size.y / float(window_size.y)
	return maxf(visible_rect.end.y - keyboard_height * scale, visible_rect.position.y)
