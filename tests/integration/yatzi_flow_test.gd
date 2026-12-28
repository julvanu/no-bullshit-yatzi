extends GdUnitTestSuite
## Playing for real, without a finger: rolling, holding, entering, the end of a game, leaving in
## the middle of a throw, and the collection.

const GameScene := preload("res://game/game_root.tscn")
const CollectionScene := preload("res://game/collection/collection_screen.tscn")
const MenuScene := preload("res://game/menu/yatzi_menu.tscn")
const C := YatziRules.Category

var _save_game: SaveGameService
var _settings: SettingsService
var _speed := 1.0


func before() -> void:
	_speed = Engine.time_scale
	Engine.time_scale = 6.0
	Engine.max_physics_steps_per_frame = 64


func after() -> void:
	Engine.time_scale = _speed
	Engine.max_physics_steps_per_frame = 8


func before_test() -> void:
	var dir := create_temp_dir("yatzi_flow/%d" % Time.get_ticks_usec())
	_save_game = auto_free(SaveGameService.new())
	_save_game.save_dir = dir
	_settings = auto_free(SettingsService.new())
	_settings.file_path = dir.path_join("settings.cfg")
	_settings.apply_to_engine = false
	add_child(_settings)
	_settings.set_value(
		SettingsService.GUIDES_SEEN,
		PackedStringArray(
			[YatziGuides.BASICS, YatziGuides.CUP, YatziGuides.COLLECTION, YatziGuides.SOUNDS]
		)
	)


func _game(saved := {}, params := {}) -> YatziGame:
	var game: YatziGame = auto_free(GameScene.instantiate())
	game.save_game = _save_game
	game.settings = _settings
	add_child(game)
	game.load_save_data(saved)
	game.start(params)
	return game


## A game in which only [param open] is still to be filled.
func _almost_finished(open: YatziRules.Category, dice: Array) -> Dictionary:
	var state := YatziMatch.new()
	for category: YatziRules.Category in C.values():
		if category != open:
			state.scores[category] = 20
	state.dice = PackedInt32Array(dice)
	state.rolls_used = 1
	return state.to_dict()


func test_a_round() -> void:
	var game := _game()
	var sheet := game.hud.sheet
	assert_int(sheet.field(C.CHANCE).look()).is_equal(ScoreField.Look.EMPTY)
	game.roll()
	assert_bool(game.hud.roll_button.disabled).is_true()
	await game.throw_ended
	assert_array(game.current.dice).is_equal(game.stage.values())
	assert_int(sheet.field(C.CHANCE).look()).is_equal(ScoreField.Look.OFFER)
	# Held dice keep their value.
	game.tap_die(1)
	var kept := game.current.dice[1]
	game.roll()
	await game.throw_ended
	assert_int(game.current.dice[1]).is_equal(kept)
	# Taps on the line only choose, however many; the button writes.
	game.tap_field(C.CHANCE)
	assert_int(sheet.field(C.CHANCE).look()).is_equal(ScoreField.Look.CHOSEN)
	assert_bool(game.hud.enter_button.visible).is_true()
	assert_int(game.current.round_number()).is_equal(1)
	for i in 2:
		sheet.field(C.CHANCE).pressed.emit()
		assert_int(game.current.round_number()).is_equal(1)
		assert_int(sheet.field(C.CHANCE).look()).is_equal(ScoreField.Look.CHOSEN)
		assert_bool(game.hud.enter_button.visible).is_true()
	game.hud.enter_button.pressed.emit()
	assert_int(game.current.round_number()).is_equal(2)
	assert_int(sheet.field(C.CHANCE).look()).is_equal(ScoreField.Look.FILLED)
	assert_bool(game.hud.enter_button.visible).is_false()


## A finger on "Roll" shakes the cup, lifting it throws.
func test_holding_the_button_shakes_and_letting_go_throws() -> void:
	var game := _game()
	var button := game.hud.roll_button
	button.button_down.emit()
	await await_millis(500)
	assert_bool(game.stage.is_shaking()).is_true()
	assert_bool(game.current.is_rolling).is_true()
	assert_int(game.current.rolls_left()).is_equal(2)
	# A disabled button would not notice the finger leaving.
	assert_bool(button.disabled).is_false()
	button.button_up.emit()
	assert_bool(button.disabled).is_true()
	await game.throw_ended
	assert_bool(game.stage.is_shaking()).is_false()
	assert_int(game.current.rolls_left()).is_equal(2)
	assert_array(game.current.dice).is_equal(game.stage.values())
	assert_bool(button.disabled).is_false()


## While the game is paused nobody notices the finger leaving the button.
func test_pausing_lets_go_of_the_cup() -> void:
	var game := _game()
	game.hud.roll_button.button_down.emit()
	await await_millis(100)
	assert_bool(game.stage.is_shaking()).is_true()
	game.pause()
	await game.throw_ended
	assert_bool(game.current.has_throw()).is_true()


func test_the_menu_dice_shake_while_the_finger_is_down() -> void:
	var menu: YatziMenu = auto_free(MenuScene.instantiate())
	menu.save_game = _save_game
	menu.settings = _settings
	add_child(menu)
	await await_millis(80)
	var touch := InputEventScreenTouch.new()
	touch.position = menu.stage.tray_rect().get_center()
	touch.pressed = true
	get_viewport().push_input(touch, true)
	await await_millis(400)
	assert_bool(menu.stage.is_shaking()).is_true()
	touch = touch.duplicate()
	touch.pressed = false
	get_viewport().push_input(touch, true)
	await menu.stage.settled
	assert_bool(menu.stage.is_shaking()).is_false()


func test_back_takes_the_choice_back_first() -> void:
	var game := _game(_almost_finished(C.CHANCE, [1, 2, 3, 4, 6]))
	game.tap_field(C.CHANCE)
	assert_bool(game.handle_back()).is_true()
	assert_int(game.chosen()).is_equal(-1)
	assert_bool(game.handle_back()).is_false()


func test_the_last_field_ends_the_game_and_counts_it_once() -> void:
	var game := _game(_almost_finished(C.YATZI, [6, 6, 6, 6, 6]))
	game.tap_field(C.YATZI)
	game.enter()
	# The result follows after a short pause.
	for i in 600:
		if game.hud.result.visible:
			break
		await get_tree().process_frame
	assert_bool(game.hud.result.visible).is_true()
	assert_bool(game.hud.sheet.visible).is_false()
	assert_int(game.profile.stat(&"games")).is_equal(1)
	assert_int(game.hud.result.tiles().size()).is_greater(0)
	# What is saved now is no finished game that could count again.
	assert_dict(game.get_save_data()).is_empty()
	assert_int(Profile.load_from(_save_game).stat(&"games")).is_equal(1)
	# A new skin is used with one tap.
	game.use_skin(Catalog.find(&"kintsugi"))
	assert_str(String(Profile.load_from(_save_game).equipped(Cosmetic.Kind.DICE).id)).is_equal(
		"kintsugi"
	)
	game.play_again()
	assert_bool(game.hud.sheet.visible).is_true()
	assert_bool(game.current.can_roll()).is_true()


func test_leaving_during_a_throw_repeats_it() -> void:
	var game := _game()
	game.roll()
	var saved := game.get_save_data()
	var again := _game(saved)
	await again.throw_ended
	assert_int(again.current.rolls_left()).is_equal(2)
	assert_bool(again.current.has_throw()).is_true()


func test_a_new_game_drops_the_saved_one() -> void:
	var game := _game(_almost_finished(C.YATZI, [6, 6, 6, 6, 6]), {YatziGame.NEW_GAME: true})
	assert_int(game.current.round_number()).is_equal(1)


func test_collection_shows_locked_skins_but_does_not_use_them() -> void:
	var screen: CollectionScreen = auto_free(CollectionScene.instantiate())
	screen.save_game = _save_game
	screen.settings = _settings
	add_child(screen)
	var amber := Catalog.find(&"amber")
	screen.tap(amber)
	assert_object(screen.shown()).is_same(amber)
	assert_str(String(screen.profile.equipped(Cosmetic.Kind.DICE).id)).is_equal("porcelain")
	assert_str(screen.describe(amber)).is_not_empty()
	screen.open_kind(Cosmetic.Kind.BOARD)
	assert_str(String(screen.shown().id)).is_equal("walnut")
	screen.profile.admin_mode = true
	screen.tap(Catalog.find(&"birch"))
	assert_str(String(screen.profile.equipped(Cosmetic.Kind.BOARD).id)).is_equal("birch")


func test_menu_offers_to_continue_a_running_game() -> void:
	_save_game.save_slot(GameHost.SAVE_SLOT, _almost_finished(C.YATZI, [6, 6, 6, 6, 6]))
	var router: FakeRouter = auto_free(FakeRouter.new())
	var menu: YatziMenu = auto_free(MenuScene.instantiate())
	menu.save_game = _save_game
	menu.settings = _settings
	menu.router = router
	add_child(menu)
	assert_str((menu.get_node(^"%PlayButton") as Button).text).is_equal("MENU_CONTINUE")
	var new_game := menu.get_node(^"%NewGameButton") as Button
	assert_bool(new_game.visible).is_true()
	# Throwing a game away takes two taps.
	new_game.pressed.emit()
	assert_array(router.asked).is_empty()
	new_game.pressed.emit()
	assert_array(router.asked).is_equal([MainMenuScreen.GAME_SCENE])
