class_name MainMenuScreen
extends ScreenBase
## Start menu: play, settings, credits and (on desktop) quit. Back on this screen quits the app,
## as Android users expect. Portrait stacks logo and buttons; landscape puts them side by side.

const GAME_SCENE := &"game"
const SETTINGS_SCENE := &"settings"
const CREDITS_SCENE := &"credits"

var platform: PlatformService

@onready var _layout: BoxContainer = %Layout
@onready var _title: Label = %Title
@onready var _version: Label = %Version
@onready var _play_button: Button = %PlayButton
@onready var _settings_button: Button = %SettingsButton
@onready var _credits_button: Button = %CreditsButton
@onready var _quit_button: Button = %QuitButton


func _ready() -> void:
	super()
	if platform == null:
		platform = get_node_or_null(^"/root/Platform") as PlatformService
	_title.text = str(ProjectSettings.get_setting("application/config/name", ""))
	_version.text = AppUpdater.version_text(
		ProjectSettings.get_setting("application/config/version", "0.0.0") as String,
		ProjectSettings.get_setting(AppUpdater.BUILD_SETTING, 0) as int
	)
	_play_button.visible = router != null and router.has_scene(GAME_SCENE)
	# Android apps don't have a quit button; back on the main menu closes the app.
	_quit_button.visible = platform == null or not platform.is_mobile()
	_play_button.pressed.connect(_go_to.bind(GAME_SCENE, true))
	_settings_button.pressed.connect(_go_to.bind(SETTINGS_SCENE, false))
	_credits_button.pressed.connect(_go_to.bind(CREDITS_SCENE, false))
	_quit_button.pressed.connect(quit_app)
	# Focus for keyboard and gamepad navigation, without a visible ring on touch screens.
	var first := _play_button if _play_button.visible else _settings_button
	first.grab_focus(true)
	resized.connect(_update_layout)
	_update_layout()


func on_back() -> void:
	quit_app()


func quit_app() -> void:
	get_tree().quit()


func _update_layout() -> void:
	_layout.vertical = size.y >= size.x


func _go_to(scene_id: StringName, with_loading_screen: bool) -> void:
	if router != null:
		router.go_to(scene_id, {}, with_loading_screen)
