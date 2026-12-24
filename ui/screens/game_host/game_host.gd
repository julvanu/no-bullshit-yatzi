class_name GameHost
extends ScreenBase
## Hosts the game: creates [member game_scene] (a [GameRoot]), loads and autosaves its data,
## and owns pausing (pause button, back button, app in background) and the pause overlay.
## Registered as scene id `game`. A game normally doesn't change this file; it implements
## [GameRoot] in `game/`.

const SAVE_SLOT := "game"
const MAIN_MENU := &"main_menu"

## The game's scene; its root must extend [GameRoot].
@export var game_scene: PackedScene
## Save automatically on pause, app background, exit and finish.
@export var autosave := true

## Injected in tests; otherwise the autoloads are used.
var save_game: SaveGameService
## Passed on to the game ([member GameRoot.settings]), like the admin mode in it
## ([method GameRoot.set_admin_mode]).
var settings: SettingsService
## The running game, or null before it started.
var game: GameRoot

var _paused := false

@onready var _game_slot: Node = %GameSlot
@onready var _overlay: PauseOverlay = %PauseOverlay
@onready var _pause_button: Button = %PauseButton


func _ready() -> void:
	animate_in = false
	super()
	process_mode = Node.PROCESS_MODE_ALWAYS
	if save_game == null:
		save_game = get_node_or_null(^"/root/SaveGame") as SaveGameService
	if settings == null:
		settings = get_node_or_null(^"/root/Settings") as SettingsService
	if settings != null:
		settings.changed.connect(_on_setting_changed)
	if event_bus != null:
		event_bus.app_paused.connect(_on_app_paused)
	_overlay.resume_requested.connect(resume_game)
	_overlay.main_menu_requested.connect(exit_to_menu)
	_pause_button.pressed.connect(pause_game)
	_start_game()


func _unhandled_input(event: InputEvent) -> void:
	# Escape is both `pause` and `ui_cancel`; ScreenBase handles it as back (see on_back).
	if event.is_action_pressed(&"pause") and not event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if _paused:
			resume_game()
		elif not game.guides.is_showing():
			pause_game()
		return
	super(event)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_autosave()


## Back: closes the overlay's settings page, resumes from pause, lets the game handle it
## ([method GameRoot.handle_back]), or pauses the game.
func on_back() -> void:
	if _overlay.is_open():
		_overlay.handle_back()
	elif _paused or game == null or not game.handle_back():
		pause_game()


func pause_game() -> void:
	if _paused or game == null:
		return
	_paused = true
	get_tree().paused = true
	game.pause()
	_autosave()
	_pause_button.visible = false
	_overlay.open()


func resume_game() -> void:
	if not _paused:
		return
	_paused = false
	_overlay.close()
	_pause_button.visible = true
	get_tree().paused = false
	game.resume()


func is_game_paused() -> bool:
	return _paused


## Saves the game's data now. Returns OK when there is nothing to save.
func save_now() -> Error:
	if save_game == null or game == null:
		return OK
	return save_game.save_slot(SAVE_SLOT, game.get_save_data())


## Saves and returns to the main menu; the back history starts fresh there.
func exit_to_menu(params: Dictionary = {}) -> void:
	_autosave()
	get_tree().paused = false
	if router != null and router.go_to(MAIN_MENU, params):
		router.clear_history()


## While a guide shows, only the guide and what it asks for can be used (ADR 0003): touches on
## the pause button go to what lies below it.
func _follow_guides() -> void:
	_pause_button.mouse_filter = (
		Control.MOUSE_FILTER_IGNORE if game.guides.visible else Control.MOUSE_FILTER_STOP
	)


func _start_game() -> void:
	game = game_scene.instantiate() as GameRoot if game_scene != null else null
	if game == null:
		push_error("GameHost: game_scene is missing or its root doesn't extend GameRoot.")
		return
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	game.settings = settings
	game.pause_button = _pause_button
	game.exit_requested.connect(exit_to_menu.bind({}))
	game.finished.connect(_on_game_finished)
	_game_slot.add_child(game)
	game.guides.visibility_changed.connect(_follow_guides)
	game.set_admin_mode(settings != null and settings.is_admin_mode())
	if save_game != null and save_game.has_slot(SAVE_SLOT):
		game.load_save_data(save_game.load_slot(SAVE_SLOT))
	game.start(router.current_params if router != null else {})


func _autosave() -> void:
	if autosave:
		save_now()


func _on_app_paused() -> void:
	# The OS may kill a background app without warning: save now (pause_game saves too).
	if _paused:
		_autosave()
	else:
		pause_game()


func _on_setting_changed(key: StringName, value: Variant) -> void:
	if key == SettingsService.ADMIN_MODE and game != null:
		game.set_admin_mode(value as bool)


func _on_game_finished(result: Dictionary) -> void:
	exit_to_menu({"result": result})
