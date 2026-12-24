class_name ThemeSwitch
extends RefCounted
## Switches the whole app between the dark and the light look (setting
## [constant SettingsService.DARK_MODE]). It changes the contents of the project theme, which
## every control uses, so controls below plain nodes and canvas layers follow too; a theme set
## on the root window would not reach them. The background is the renderer's clear color.
## [br]Both themes are generated from their design tokens by `tools/build_theme.sh`.

const DARK_THEME_PATH := "res://ui/theme/theme.tres"
const LIGHT_THEME_PATH := "res://ui/theme/theme_light.tres"

## The project theme is the dark one until the first switch.
static var _is_dark := true


## Shows the dark or the light look everywhere, at once.
static func apply(dark: bool) -> void:
	if dark == _is_dark:
		return
	var project_theme := ThemeDB.get_project_theme()
	# Read past the cache: the cached dark theme is the project theme itself, which changes here.
	var path := DARK_THEME_PATH if dark else LIGHT_THEME_PATH
	var wanted := ResourceLoader.load(path, "Theme", ResourceLoader.CACHE_MODE_IGNORE) as Theme
	if project_theme == null or wanted == null:
		push_error("ThemeSwitch: cannot switch to %s." % path)
		return
	_is_dark = dark
	project_theme.clear()
	project_theme.merge_with(wanted)
	RenderingServer.set_default_clear_color(
		wanted.get_color(&"background", ThemeBuilder.APP_BACKGROUND)
	)
