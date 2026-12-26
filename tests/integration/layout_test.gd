extends GdUnitTestSuite
## Nothing on the screen covers the dice: tray and dice rest always lie completely in the free
## space above the score sheet, on every display and with every notch.

const GameScene := preload("res://game/game_root.tscn")

var _settings: SettingsService


func before_test() -> void:
	_settings = auto_free(SettingsService.new())
	_settings.file_path = (create_temp_dir("layout/%d" % Time.get_ticks_usec()).path_join(
		"settings.cfg"
	))
	_settings.apply_to_engine = false
	add_child(_settings)


func _game_on(screen: Vector2i, insets: Vector2) -> YatziGame:
	var viewport: SubViewport = auto_free(SubViewport.new())
	viewport.size = screen
	viewport.own_world_3d = true
	add_child(viewport)
	var game: YatziGame = GameScene.instantiate()
	game.settings = _settings
	viewport.add_child(game)
	game.start({})
	await _frames(3)
	var all := Rect2(Vector2.ZERO, screen)
	game.hud.apply_insets(all, all.grow_individual(0, -insets.x, 0, -insets.y))
	await _frames(3)
	return game


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func test_the_table_stays_free(
	screen: Vector2i,
	insets: Vector2,
	_test_parameters := [
		[Vector2i(1080, 1920), Vector2.ZERO],
		[Vector2i(1080, 1920), Vector2(90, 130)],
		[Vector2i(1080, 2340), Vector2.ZERO],
		[Vector2i(1080, 2400), Vector2(110, 60)],
		[Vector2i(1080, 2640), Vector2(110, 60)],
		[Vector2i(1440, 1920), Vector2(60, 60)],
		[Vector2i(1700, 1920), Vector2(0, 60)],
	]
) -> void:
	var game := await _game_on(screen, insets)
	var space := game.hud.tray_space()
	var table := game.stage.table_rect()
	(
		assert_bool(space.grow(1.0).encloses(table))
		. override_failure_message("The table %s leaves its space %s" % [table, space])
		. is_true()
	)


func test_the_table_follows_when_the_free_space_only_moves() -> void:
	var screen := Vector2i(1080, 2340)
	var game := await _game_on(screen, Vector2(120, 0))
	var all := Rect2(Vector2.ZERO, screen)
	game.hud.apply_insets(all, all.grow_individual(0, 0, 0, -120))
	await _frames(3)
	assert_bool(game.hud.tray_space().grow(1.0).encloses(game.stage.table_rect())).is_true()


func test_the_table_uses_the_free_space() -> void:
	var game := await _game_on(Vector2i(1080, 1920), Vector2.ZERO)
	assert_float(game.stage.table_rect().size.y).is_greater(game.hud.tray_space().size.y * 0.95)


func test_no_guide_card_covers_the_dice(
	screen: Vector2i, _test_parameters := [[Vector2i(1080, 1920)], [Vector2i(1080, 2400)]]
) -> void:
	var game := await _game_on(screen, Vector2(60, 60))
	assert_bool(game.guides.is_showing()).is_true()
	for step in 3:
		assert_int(game.guides.current_step()).is_equal(step)
		await _frames(2)
		assert_bool(game.guides.card_rect().intersects(game.stage.table_rect())).is_false()
		game.guides.next()
	assert_bool(game.guides.is_showing()).is_false()


## The cup hides nothing the player needs: the dice put aside stay in sight.
func test_the_cup_leaves_the_held_dice_in_sight(
	screen: Vector2i, _test_parameters := [[Vector2i(1080, 1920)], [Vector2i(1080, 2400)]]
) -> void:
	var game := await _game_on(screen, Vector2(60, 60))
	game.stage.show_values(PackedInt32Array([6, 6, 1, 2, 3]), [true, false, true, false, true])
	game.stage.shake([1, 3])
	var seen := 0
	for i in 150:
		if i == 90:
			game.stage.let_go()
		await get_tree().physics_frame
		var cup := game.stage.cup_rect()
		seen += int(cup.has_area())
		for index: int in [0, 2, 4]:
			assert_bool(cup.intersects(game.stage.die_rect(index))).is_false()
	assert_int(seen).is_greater(90)


func test_the_cheer_leaves_the_dice_in_sight() -> void:
	var game := await _game_on(Vector2i(1080, 1920), Vector2.ZERO)
	game.hud.shout("Yatzi!")
	assert_bool(game.hud.shout_rect().has_area()).is_true()
	assert_bool(game.hud.shout_rect().intersects(game.stage.table_rect())).is_false()


## Android shows and hides its bars: the window grows, the free space stays where it is.
func test_the_table_stays_free_when_the_screen_changes() -> void:
	var game := await _game_on(Vector2i(1080, 2280), Vector2.ZERO)
	var viewport := game.get_parent() as SubViewport
	for change: Array in [[2400, 0], [2560, 160], [2400, 0], [1920, 0]]:
		var height: int = change[0]
		var bottom: int = change[1]
		viewport.size = Vector2i(1080, height)
		var all := Rect2(0, 0, 1080, height)
		game.hud.apply_insets(all, all.grow_individual(0, 0, 0, -bottom))
		await _frames(3)
		var table := game.stage.table_rect()
		var space := game.hud.tray_space()
		(
			assert_bool(space.grow(1.0).encloses(table))
			. override_failure_message(
				"%s: the table %s leaves its space %s" % [change, table, space]
			)
			. is_true()
		)
