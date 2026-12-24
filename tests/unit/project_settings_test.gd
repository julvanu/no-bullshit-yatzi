extends GdUnitTestSuite
## Guards the template's core project settings against accidental changes.

const WARNINGS_PREFIX := "debug/gdscript/warnings/"
const LEVEL_WARN := 1
const LEVEL_ERROR := 2
const STRICT_TYPING_WARNINGS: Array[String] = [
	"untyped_declaration",
	"unsafe_method_access",
	"unsafe_property_access",
	"unsafe_call_argument",
]


func test_orientation_matches_base_resolution() -> void:
	# The template defaults to portrait; tools/new_game.py can switch a game to landscape.
	var orientation: int = ProjectSettings.get_setting("display/window/handheld/orientation")
	var width: int = ProjectSettings.get_setting("display/window/size/viewport_width")
	var height: int = ProjectSettings.get_setting("display/window/size/viewport_height")
	assert_int(orientation).is_in([DisplayServer.SCREEN_PORTRAIT, DisplayServer.SCREEN_LANDSCAPE])
	assert_bool(height > width).is_equal(orientation == DisplayServer.SCREEN_PORTRAIT)


func test_back_button_does_not_quit() -> void:
	assert_bool(ProjectSettings.get_setting("application/config/quit_on_go_back")).is_false()


func test_strict_typing_is_enforced() -> void:
	for warning in STRICT_TYPING_WARNINGS:
		var level: int = ProjectSettings.get_setting(WARNINGS_PREFIX + warning)
		assert_int(level).override_failure_message("%s must be an error" % warning).is_equal(
			LEVEL_ERROR
		)


func test_no_warning_is_left_at_warn_level() -> void:
	# Headless runs (hook, CI) only report errors, so every enabled warning must be an error.
	var at_warn_level: Array[String] = []
	for prop in ProjectSettings.get_property_list():
		var setting: String = prop["name"]
		if not setting.begins_with(WARNINGS_PREFIX) or prop["type"] != TYPE_INT:
			continue
		if ProjectSettings.get_setting(setting) == LEVEL_WARN:
			at_warn_level.append(setting)
	assert_array(at_warn_level).is_empty()
