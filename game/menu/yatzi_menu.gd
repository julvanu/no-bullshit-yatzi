class_name YatziMenu
extends MainMenuScreen
## The start screen: the title as a collage, the player's own board and dice, and the game one
## tap away. The dice can be thrown here too, just because it is fun.

const COLLECTION_SCENE := &"collection"

## Injected in tests; otherwise the autoloads are used.
var save_game: SaveGameService
var settings: SettingsService
var updates: UpdatesService
var profile: Profile
var guides := GuideOverlay.new()

var stage := DiceStage.new()
## The "new game" button that was tapped once.
var _asked: Button

@onready var _small_title: CutoutWord = %SmallTitle
@onready var _big_title: CutoutWord = %BigTitle
@onready var _stage_space: Control = %StageSpace
@onready var _collection_button: Button = %CollectionButton
@onready var _new_game_button: Button = %NewGameButton
@onready var _duel_button: Button = %DuelButton
@onready var _new_duel_button: Button = %NewDuelButton
@onready var _update_button: Button = %UpdateButton
@onready var _best_paper: PanelContainer = %BestPaper
@onready var _best: Label = %Best


func _ready() -> void:
	super()
	if save_game == null:
		save_game = get_node_or_null(^"/root/SaveGame") as SaveGameService
	if settings == null:
		settings = get_node_or_null(^"/root/Settings") as SettingsService
	if updates == null:
		updates = get_node_or_null(^"/root/Updates") as UpdatesService
	profile = Profile.load_from(save_game)
	profile.admin_mode = settings != null and settings.is_admin_mode()
	add_child(stage)
	var sounds := StageSounds.new(stage)
	sounds.settings = settings
	add_child(sounds)
	stage.apply(profile)
	stage.show_values(PackedInt32Array([6, 1, 5, 3, 4]), [])
	_stage_space.item_rect_changed.connect(_fit_stage)
	_fit_stage.call_deferred()
	_small_title.text = "No Bullshit"
	_big_title.text = "Yatzi"
	_small_title.cut_seed = 4
	_big_title.cut_seed = 22
	_small_title.pop()
	_big_title.pop()
	_dress(profile.palette())
	_show_progress()
	_collection_button.pressed.connect(_go_to.bind(COLLECTION_SCENE, false))
	_new_game_button.pressed.connect(_ask_for_new_game.bind(_new_game_button, {}))
	var for_two := {YatziGame.TWO_PLAYERS: true}
	_duel_button.pressed.connect(_play.bind(for_two))
	_new_duel_button.pressed.connect(_ask_for_new_game.bind(_new_duel_button, for_two))
	guides.book.settings = settings
	add_child(guides)
	guides.offer(YatziGuides.SOUNDS, YatziGuides.sounds(_settings_button))
	if updates != null:
		_update_button.pressed.connect(updates.install)
		updates.ready_to_install_changed.connect(_show_update)
		_show_update(updates.is_ready_to_install())


func on_back() -> void:
	if guides.is_showing():
		guides.skip()
	else:
		super()


## Wherever the finger is by now: lifting it throws.
func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch != null and not touch.pressed:
		stage.let_go()


func _unhandled_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch != null and touch.pressed and stage.tray_rect().has_point(touch.position):
		get_viewport().set_input_as_handled()
		if not stage.is_throwing():
			stage.shake([0, 1, 2, 3, 4])
		return
	super(event)


## The menu is always one column; on wide screens the tray simply gets smaller.
func _update_layout() -> void:
	pass


func _fit_stage() -> void:
	stage.fit(_stage_space.get_global_rect())


## A new version is downloaded: one more button, for which the tray makes room.
func _show_update(is_ready: bool) -> void:
	_update_button.visible = is_ready
	if is_ready:
		guides.offer(YatziGuides.UPDATE, YatziGuides.update(_update_button))


func _dress(palette: TablePalette) -> void:
	_small_title.colors = palette.scraps
	_big_title.colors = palette.scraps
	YatziUi.dress_button(_play_button, palette.button, palette.on_button, 5)
	_play_button.add_theme_font_size_override(&"font_size", 64)
	YatziUi.dress_button(_new_game_button, palette.paper, palette.ink, 14)
	YatziUi.dress_button(_duel_button, palette.paper_alt, palette.ink, 11)
	YatziUi.dress_button(_new_duel_button, palette.paper, palette.ink, 15)
	YatziUi.dress_button(_update_button, palette.paper, palette.ink, 21)
	YatziUi.dress_button(_collection_button, palette.paper_alt, palette.ink, 9)
	var others: Array[Button] = [_settings_button, _credits_button, _quit_button]
	for i in others.size():
		YatziUi.dress_button(others[i], palette.paper, palette.ink, 17 + i)
		others[i].add_theme_font_size_override(&"font_size", 38)
	_best_paper.add_theme_stylebox_override(
		&"panel", CutPaper.make(palette.paper, 6, Vector2(30, 10))
	)
	for l: Label in [_best, _version]:
		l.add_theme_color_override(&"font_color", palette.ink)


func _show_progress() -> void:
	var saved: Dictionary = {}
	if save_game != null and save_game.has_slot(GameHost.SAVE_SLOT):
		saved = save_game.load_slot(GameHost.SAVE_SLOT)
	var is_running := YatziMatch.from_dict(saved).is_started()
	_play_button.text = "MENU_CONTINUE" if is_running else "MENU_PLAY"
	_new_game_button.visible = is_running
	var stored: Variant = saved.get(YatziGame.DUEL_DATA)
	var is_duel_running := (
		stored is Dictionary and YatziDuel.from_dict(stored as Dictionary).is_started()
	)
	_duel_button.text = "MENU_TWO_CONTINUE" if is_duel_running else "MENU_TWO_PLAYERS"
	_new_duel_button.visible = is_duel_running
	_best.text = tr("MENU_BEST") % profile.stat(&"best")
	_best.visible = profile.stat(&"best") > 0


## A running game is only thrown away after a second tap.
func _ask_for_new_game(button: Button, params: Dictionary) -> void:
	if _asked != button:
		if _asked != null:
			_asked.text = "MENU_NEW_GAME"
		_asked = button
		button.text = "MENU_NEW_GAME_SURE"
	else:
		_play(params.merged({YatziGame.NEW_GAME: true}))


func _play(params: Dictionary) -> void:
	if router != null:
		router.go_to(GAME_SCENE, params, true)
