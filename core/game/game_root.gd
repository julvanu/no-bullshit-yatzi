class_name GameRoot
extends Node
## The contract between the template and a game. The root node of `game/game_root.tscn`
## extends this class; everything game-specific lives below it. [GameHost] creates it and calls,
## in this order: [method set_admin_mode], [method load_save_data] (if a save exists),
## [method start], then [method pause] / [method resume] any number of times,
## [method set_admin_mode] again whenever admin mode is switched, and [method get_save_data]
## whenever it autosaves (app sent to background, pause, leaving the game).
## [br]The root is a plain [Node], so the game can put a Node2D, Node3D or Control world below it.
## While paused, the tree is paused: nodes with the default process mode stop.
## [br]Explain the gameplay and every special feature with [member guides].

## Ask the host to save and return to the main menu.
@warning_ignore("unused_signal")
signal exit_requested
## The game (or a run) is over. The host saves and returns to the main menu with
## `{"result": result}` as scene parameters. Show your own result screen before, if you like.
@warning_ignore("unused_signal")
signal finished(result: Dictionary)

## Canvas layer of the [member guides]: above the game and the host's
## pause button, below the pause overlay.
const GUIDE_LAYER := 40

## Injected by the host (and in tests); where the guides seen are remembered.
var settings: SettingsService
## The host's pause button, so that a game can give it its own look. Null in tests of the game.
var pause_button: Button
## Shows the game's first-time guides (docs/adr/0003-in-game-guides.md), created on first use:
## [code]guides.offer(&"basics", steps, self)[/code]. Passing the game (or a part of it) stops it
## while the guide is showing.
var guides: GuideOverlay:
	get:
		if _guides == null:
			_guides = _create_guides()
		return _guides

## True while admin mode is on ([constant SettingsService.ADMIN_MODE]): unlock everything a
## player would otherwise have to earn (levels, items, ...). Set through [method set_admin_mode].
var admin_mode := false

var _guides: GuideOverlay


## The host calls this before [method load_save_data] and [method start], and again whenever
## admin mode is switched in the settings (also from the pause overlay). Override it to unlock
## or relock content; call [code]super(enabled)[/code] to keep [member admin_mode] up to date.
func set_admin_mode(enabled: bool) -> void:
	admin_mode = enabled


## Starts the game. [param params] are the parameters the main menu passed to the router
## (for example a level id).
func start(_params: Dictionary) -> void:
	pass


## The game is being paused (pause button, back button, app sent to background).
func pause() -> void:
	pass


func resume() -> void:
	pass


## Plain Godot values only (no Objects); stored with SaveGame in the slot [constant
## GameHost.SAVE_SLOT]. Bump [member SaveGameService.schema_version] when the layout changes.
func get_save_data() -> Dictionary:
	return {}


## Called before [method start] with the data from [method get_save_data] of the last session.
func load_save_data(_data: Dictionary) -> void:
	pass


## The user asked to go back (Android back, Escape, gamepad B). Return true if the game handled
## it (for example by closing one of its own screens); false lets the host pause the game.
## Skips the guide that is showing: overrides start with [code]if super(): return true[/code].
func handle_back() -> bool:
	if _guides == null or not _guides.is_showing():
		return false
	_guides.skip()
	return true


func _create_guides() -> GuideOverlay:
	var layer := CanvasLayer.new()
	layer.name = "Guides"
	layer.layer = GUIDE_LAYER
	# Keeps running while a guide stops the game, but not while the host paused the app.
	layer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(layer)
	var overlay := GuideOverlay.new()
	overlay.book.settings = settings
	layer.add_child(overlay)
	return overlay
