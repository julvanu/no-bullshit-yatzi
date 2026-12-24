class_name PauseOverlay
extends CanvasLayer
## Pause menu drawn above the game: resume, settings (inline) and back to the main menu.
## It only shows UI and emits signals; the owner (the game host) pauses the tree and decides
## what "main menu" means (save first, ...). It keeps working while the tree is paused.

signal resume_requested
signal main_menu_requested

## Height of the settings list; less on short (landscape) screens.
const SETTINGS_HEIGHT := 1100.0
## Room left for the card's title, padding and back button.
const SETTINGS_CHROME_HEIGHT := 420.0

@onready var _menu: Control = %Menu
@onready var _settings_page: Control = %SettingsPage
@onready var _settings_scroll: Control = %Scroll
@onready var _resume_button: Button = %ResumeButton
@onready var _settings_button: Button = %SettingsButton
@onready var _main_menu_button: Button = %MainMenuButton
@onready var _settings_back_button: Button = %SettingsBackButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_resume_button.pressed.connect(resume_requested.emit)
	_main_menu_button.pressed.connect(main_menu_requested.emit)
	_settings_button.pressed.connect(_show_page.bind(true))
	_settings_back_button.pressed.connect(_show_page.bind(false))


func open() -> void:
	_show_page(false)
	visible = true
	_resume_button.grab_focus(true)


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


## Back while open: leaves the settings page, otherwise asks to resume.
func handle_back() -> void:
	if _settings_page.visible:
		_show_page(false)
	else:
		resume_requested.emit()


func is_settings_open() -> bool:
	return visible and _settings_page.visible


func _show_page(settings: bool) -> void:
	var available := get_viewport().get_visible_rect().size.y - SETTINGS_CHROME_HEIGHT
	_settings_scroll.custom_minimum_size.y = clampf(available, 300.0, SETTINGS_HEIGHT)
	_menu.visible = not settings
	_settings_page.visible = settings
