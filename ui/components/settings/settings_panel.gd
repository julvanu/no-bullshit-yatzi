class_name SettingsPanel
extends VBoxContainer
## Reusable settings list (audio, language, frame rate, dark mode, vibration, "Show guides again",
## updates, debug, admin mode). Used by the settings screen and the pause overlay. A game adds its
## own rows to `game/settings_rows.tscn` ([member game_rows]), not here.

## A scene with the game's own setting rows ([SettingSlider], [SettingToggle],
## [SettingOption], ...); they are bound to the settings like the template's rows.
@export var game_rows: PackedScene
## Show the update section (only where the build supports updates, see [UpdateSection]). The
## pause overlay turns it off: installing an update restarts the app.
@export var show_updates := true

## Optional; injected in tests. Rows bind to the `Settings` autoload by themselves.
var settings: SettingsService
var platform: PlatformService

@onready var _game_slot: Control = %GameRows
@onready var _vibration: SettingToggle = %Vibration
@onready var _debug_section: Control = %DebugSection
@onready var _update_section: UpdateSection = %UpdateSection
@onready var _reset_button: Button = %ResetButton


func _ready() -> void:
	if settings == null:
		settings = get_node_or_null(^"/root/Settings") as SettingsService
	if platform == null:
		platform = get_node_or_null(^"/root/Platform") as PlatformService
	_add_game_rows()
	if settings != null:
		for row in find_children("*", "", true, false):
			if row.has_method(&"bind"):
				row.call(&"bind", settings)
	# Vibration only matters on phones; debug builds show it everywhere for testing.
	_vibration.visible = OS.is_debug_build() or (platform != null and platform.is_mobile())
	_debug_section.visible = OS.is_debug_build()
	_update_section.visible = show_updates and _update_section.is_supported()
	_reset_button.pressed.connect(_on_reset_pressed)


func _add_game_rows() -> void:
	var rows := game_rows.instantiate() if game_rows != null else null
	_game_slot.visible = rows != null and rows.get_child_count() > 0
	if rows == null:
		return
	# Before they enter the tree, where they would otherwise bind to the autoload.
	for row in rows.find_children("*", "", true, false):
		if row.has_method(&"bind"):
			row.set(&"settings", settings)
	_game_slot.add_child(rows)


func _on_reset_pressed() -> void:
	if settings != null:
		settings.reset_to_defaults()
