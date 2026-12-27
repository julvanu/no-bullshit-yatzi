extends GdUnitTestSuite
## Two players on one phone: taking turns, passing the phone on, the winner, saving next to the
## game of one player, and the way there from the menu.

const GameScene := preload("res://game/game_root.tscn")
const MenuScene := preload("res://game/menu/yatzi_menu.tscn")
const C := YatziRules.Category
const TWO := {YatziGame.TWO_PLAYERS: true}

var _save_game: SaveGameService
var _settings: SettingsService


func before_test() -> void:
	var dir := create_temp_dir("duel_flow/%d" % Time.get_ticks_usec())
	_save_game = auto_free(SaveGameService.new())
	_save_game.save_dir = dir
	_settings = auto_free(SettingsService.new())
	_settings.file_path = dir.path_join("settings.cfg")
	_settings.apply_to_engine = false
	add_child(_settings)
	_settings.set_value(
		SettingsService.GUIDES_SEEN,
		PackedStringArray(
			[YatziGuides.BASICS, YatziGuides.CUP, YatziGuides.DUEL, YatziGuides.SOUNDS]
		)
	)


func _game(saved := {}, params := TWO, screen: Node = self) -> YatziGame:
	var game: YatziGame = auto_free(GameScene.instantiate())
	game.save_game = _save_game
	game.settings = _settings
	screen.add_child(game)
	game.load_save_data(saved)
	game.start(params)
	return game


func _frames_until(condition: Callable) -> void:
	for i in 300:
		if condition.call() == true:
			return
		await get_tree().process_frame


## Puts a throw on the table without throwing, and writes it.
func _play(game: YatziGame, category: YatziRules.Category, dice: Array) -> void:
	game.current.begin_roll()
	game.current.finish_roll(PackedInt32Array(dice))
	game.tap_field(category)
	game.enter()


## Both sheets are full but for the Yatzi; the first player is about to write.
func _last_round(first: int, second: int) -> Dictionary:
	var duel := YatziDuel.new()
	for i in 2:
		for category: YatziRules.Category in C.values():
			if category != C.YATZI:
				duel.players[i].scores[category] = [first, second][i]
	return {"duel": duel.to_dict()}


func test_the_phone_is_passed_on_after_every_turn() -> void:
	var game := _game()
	var hud := game.hud
	# The first player starts right away.
	assert_bool(hud.sheet.visible).is_true()
	assert_bool(hud.turn.visible).is_false()
	_play(game, C.CHANCE, [1, 2, 3, 4, 6])
	# For a moment the player sees what they have written, and nobody can play.
	assert_int(hud.sheet.field(C.CHANCE).look()).is_equal(ScoreField.Look.FILLED)
	assert_bool(hud.roll_button.disabled).is_true()
	game.roll()
	assert_bool(game.current.is_rolling).is_false()
	await _frames_until(func() -> bool: return hud.turn.visible)
	assert_bool(hud.turn.visible).is_true()
	assert_bool(hud.sheet.visible).is_false()
	assert_bool(hud.roll_button.is_visible_in_tree()).is_false()
	hud.turn.ready_button.pressed.emit()
	assert_bool(hud.turn.visible).is_false()
	assert_bool(hud.roll_button.is_visible_in_tree()).is_true()
	assert_bool(hud.roll_button.disabled).is_false()
	assert_int(hud.sheet.field(C.CHANCE).look()).is_equal(ScoreField.Look.EMPTY)
	_play(game, C.CHANCE, [6, 6, 6, 6, 5])
	await _frames_until(func() -> bool: return hud.turn.visible)
	hud.turn.ready_button.pressed.emit()
	assert_int(game.current.total()).is_equal(16)
	assert_int(game.duel.other().total()).is_equal(29)


func test_the_end_names_the_winner_and_counts_both_sheets() -> void:
	var game := _game(_last_round(10, 12))
	assert_bool(game.hud.turn.visible).is_true()
	game.take_turn()
	_play(game, C.YATZI, [6, 6, 6, 6, 6])
	await _frames_until(func() -> bool: return game.hud.turn.visible)
	assert_bool(game.hud.result.visible).is_false()
	game.take_turn()
	_play(game, C.YATZI, [1, 2, 3, 4, 6])
	await _frames_until(func() -> bool: return game.hud.result.visible)
	assert_bool(game.hud.result.visible).is_true()
	assert_bool(game.hud.turn.visible).is_false()
	# 12 * 10 + 50 against 12 * 12 + 35 (its upper section reaches the bonus).
	assert_str(game.hud.result.headline()).is_equal(tr("RESULT_WINS") % (tr("PLAYER") % 2))
	assert_int(game.profile.stat(&"games")).is_equal(2)
	assert_int(game.profile.stat(&"yatzis")).is_equal(1)
	assert_int(game.profile.stat(&"best")).is_equal(179)
	assert_dict(game.get_save_data()).is_empty()
	# The other player begins the next game.
	game.play_again()
	assert_int(game.duel.turn).is_equal(1)
	assert_bool(game.hud.turn.visible).is_true()
	assert_bool(game.hud.result.visible).is_false()


func test_a_draw() -> void:
	var game := _game(_last_round(10, 10))
	for i in 2:
		game.take_turn()
		_play(game, C.YATZI, [1, 2, 3, 4, 6])
		await _frames_until(func() -> bool: return game.hud.turn.visible or game.hud.result.visible)
	assert_str(game.hud.result.headline()).is_equal("RESULT_DRAW")


## Neither game costs the player the other one.
func test_the_game_of_one_player_is_kept_beside_it() -> void:
	var solo := YatziMatch.new()
	solo.scores[C.SIXES] = 24
	var game := _game(solo.to_dict())
	assert_int(game.current.total()).is_equal(0)
	_play(game, C.CHANCE, [1, 2, 3, 4, 6])
	var saved: Dictionary = JSON.parse_string(JSON.stringify(game.get_save_data()))
	assert_int(_game(saved, {}).current.total()).is_equal(24)
	var again := _game(saved)
	assert_int(again.duel.turn).is_equal(1)
	assert_int(again.duel.other().total()).is_equal(16)
	# It goes on with passing the phone, as nobody knows who holds it now.
	assert_bool(again.hud.turn.visible).is_true()
	# A new game for two leaves the other one alone, and the other way round.
	var params := TWO.merged({YatziGame.NEW_GAME: true})
	assert_int(YatziMatch.from_dict(_game(saved, params).get_save_data()).total()).is_equal(24)
	assert_dict(_game(saved, {YatziGame.NEW_GAME: true}).get_save_data()).contains_keys(["duel"])


func test_leaving_during_a_throw_repeats_it() -> void:
	var game := _game()
	game.roll()
	var again := _game(game.get_save_data())
	assert_bool(again.hud.turn.visible).is_false()
	await again.throw_ended
	assert_int(again.current.rolls_left()).is_equal(2)


func test_the_menu_leads_to_the_game_for_two() -> void:
	var router: FakeRouter = auto_free(FakeRouter.new())
	var menu := _menu(router)
	var button := menu.get_node(^"%DuelButton") as Button
	var new_game := menu.get_node(^"%NewDuelButton") as Button
	assert_bool(new_game.visible).is_false()
	button.pressed.emit()
	assert_array(router.asked).is_equal([MainMenuScreen.GAME_SCENE])
	assert_dict(router.last_params).is_equal(TWO)


func test_the_menu_offers_to_continue_the_game_for_two() -> void:
	_save_game.save_slot(GameHost.SAVE_SLOT, _last_round(1, 2))
	var router: FakeRouter = auto_free(FakeRouter.new())
	var menu := _menu(router)
	# The game of one player has not begun.
	assert_str((menu.get_node(^"%PlayButton") as Button).text).is_equal("MENU_PLAY")
	assert_bool((menu.get_node(^"%NewGameButton") as Button).visible).is_false()
	assert_str((menu.get_node(^"%DuelButton") as Button).text).is_equal("MENU_TWO_CONTINUE")
	var new_game := menu.get_node(^"%NewDuelButton") as Button
	assert_bool(new_game.visible).is_true()
	new_game.pressed.emit()
	assert_array(router.asked).is_empty()
	new_game.pressed.emit()
	assert_dict(router.last_params).is_equal(TWO.merged({YatziGame.NEW_GAME: true}))


func _menu(router: FakeRouter) -> YatziMenu:
	var menu: YatziMenu = auto_free(MenuScene.instantiate())
	menu.save_game = _save_game
	menu.settings = _settings
	menu.router = router
	add_child(menu)
	return menu


func test_the_guide_explains_it_once() -> void:
	_settings.set_value(
		SettingsService.GUIDES_SEEN, PackedStringArray([YatziGuides.BASICS, YatziGuides.CUP])
	)
	assert_bool(_game({}, {}).guides.is_showing()).is_false()
	var game := _game()
	assert_str(String(game.guides.current_id())).is_equal(String(YatziGuides.DUEL))
	assert_bool(game.handle_back()).is_true()
	assert_bool(game.guides.is_showing()).is_false()
	assert_bool(_game().guides.is_showing()).is_false()
	_settings.set_value(SettingsService.GUIDES_SEEN, PackedStringArray())
	# Beginners learn the game first. No guide points at buttons that are not there yet.
	assert_str(String(_game().guides.current_id())).is_equal(String(YatziGuides.BASICS))
	var between := _game(_last_round(1, 2))
	assert_bool(between.guides.is_showing()).is_false()
	between.take_turn()
	assert_bool(between.guides.is_showing()).is_true()


func test_passing_the_phone_covers_no_dice(
	size: Vector2i, _test_parameters := [[Vector2i(1080, 1920)], [Vector2i(1080, 2400)]]
) -> void:
	var viewport: SubViewport = auto_free(SubViewport.new())
	viewport.size = size
	viewport.own_world_3d = true
	add_child(viewport)
	var game := _game(_last_round(20, 20), TWO, viewport)
	for i in 4:
		await get_tree().process_frame
	var table := game.stage.table_rect()
	var paper := game.hud.turn.get_global_rect()
	assert_bool(paper.has_area()).is_true()
	assert_bool(table.intersects(paper)).is_false()
	assert_bool(Rect2(Vector2.ZERO, size).encloses(paper)).is_true()
	assert_bool(paper.encloses(game.hud.turn.ready_button.get_global_rect())).is_true()
	# The table stays where it is when the sheet comes back.
	game.take_turn()
	for i in 4:
		await get_tree().process_frame
	assert_vector(game.stage.table_rect().size).is_equal_approx(table.size, Vector2.ONE)


func test_the_guide_covers_no_dice() -> void:
	_settings.set_value(SettingsService.GUIDES_SEEN, PackedStringArray([YatziGuides.BASICS]))
	var viewport: SubViewport = auto_free(SubViewport.new())
	viewport.size = Vector2i(1080, 1920)
	viewport.own_world_3d = true
	add_child(viewport)
	var game := _game({}, TWO, viewport)
	game.guides.skip()
	for step in 2:
		assert_str(String(game.guides.current_id())).is_equal(String(YatziGuides.DUEL))
		for i in 4:
			await get_tree().process_frame
		assert_bool(game.guides.card_rect().intersects(game.stage.table_rect())).is_false()
		game.guides.next()
	assert_bool(game.guides.is_showing()).is_false()


func test_the_paper_on_top_belongs_to_the_next_player() -> void:
	var game := _game(_last_round(20, 10))
	assert_bool(game.hud.turn.visible).is_true()
	var texts: Array[String] = []
	for label in game.hud.score_paper().find_children("*", "Label", true, false):
		texts.append((label as Label).text)
	var rival := "%s: %d" % [YatziUi.player_name(1), game.duel.other().total()]
	assert_array(texts).contains([YatziUi.player_name(0) + " · 13/13", rival])
