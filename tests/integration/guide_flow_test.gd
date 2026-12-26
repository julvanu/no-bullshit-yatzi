extends GdUnitTestSuite
## The guide of the first game: shown on the first start only, the game waits meanwhile, back
## skips it instead of pausing, and doing what it says moves it on.

const HostScene := preload("res://ui/screens/game_host/game_host.tscn")

var _settings: SettingsService
var _save_game: SaveGameService


func before_test() -> void:
	var dir := create_temp_dir("guide_flow/%d" % Time.get_ticks_usec())
	_settings = auto_free(SettingsService.new())
	_settings.file_path = dir.path_join("settings.cfg")
	_settings.apply_to_engine = false
	add_child(_settings)
	_save_game = auto_free(SaveGameService.new())
	_save_game.save_dir = dir


func after_test() -> void:
	get_tree().paused = false


func _host() -> GameHost:
	var host: GameHost = HostScene.instantiate()
	host.save_game = _save_game
	host.router = auto_free(FakeRouter.new())
	host.settings = _settings
	auto_free(host)
	add_child(host)
	return host


func test_the_first_start_explains_the_game_once() -> void:
	var host := _host()
	var game := host.game as YatziGame
	assert_str(String(game.guides.current_id())).is_equal(String(YatziGuides.BASICS))
	# The game waits while the guide explains something, the guide itself keeps running. Only a
	# step that asks the player to do something lets the game run.
	assert_bool(game.can_process()).is_true()
	game.guides.next()
	game.guides.next()
	assert_bool(game.can_process()).is_false()
	assert_bool(game.guides.can_process()).is_true()
	# Back skips the guide; it doesn't pause.
	host.on_back()
	assert_bool(game.guides.is_showing()).is_false()
	assert_bool(host.is_game_paused()).is_false()
	assert_bool(game.can_process()).is_true()
	host.on_back()
	assert_bool(host.is_game_paused()).is_true()
	get_tree().paused = false
	# The next start shows no guide, until the player asks for them in the settings.
	assert_bool((_host().game as YatziGame).guides.is_showing()).is_false()
	_settings.set_value(SettingsService.GUIDES_SEEN, PackedStringArray())
	assert_bool((_host().game as YatziGame).guides.is_showing()).is_true()


## Who knows the game already learns about the cup, once; new players learn it with the basics.
func test_the_cup_is_explained_to_players_who_know_the_game() -> void:
	_settings.set_value(SettingsService.GUIDES_SEEN, PackedStringArray([YatziGuides.BASICS]))
	var game := _host().game as YatziGame
	assert_str(String(game.guides.current_id())).is_equal(String(YatziGuides.CUP))
	game.guides.skip()
	assert_bool((_host().game as YatziGame).guides.is_showing()).is_false()
	_settings.set_value(SettingsService.GUIDES_SEEN, PackedStringArray())
	var beginner := _host().game as YatziGame
	assert_str(String(beginner.guides.current_id())).is_equal(String(YatziGuides.BASICS))
	beginner.guides.skip()
	assert_bool(beginner.guides.is_showing()).is_false()
	assert_bool((_host().game as YatziGame).guides.is_showing()).is_false()


func test_pausing_the_app_stops_a_guide_too() -> void:
	var host := _host()
	host.pause_game()
	assert_bool(host.game.guides.can_process()).is_false()
	host.resume_game()
	assert_bool(host.game.guides.is_showing()).is_true()
	assert_bool(host.game.guides.can_process()).is_true()


## A finger, as Android sends it: the touch, and the mouse event Godot makes from it for buttons.
func _tap(at: Vector2) -> void:
	for is_down: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = at
		touch.pressed = is_down
		get_viewport().push_input(touch, true)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = at
		click.global_position = at
		click.pressed = is_down
		get_viewport().push_input(click, true)


func test_doing_what_the_guide_says_moves_it_on() -> void:
	var game := _host().game as YatziGame
	await await_millis(80)
	# The guide says "throw": the score sheet does nothing yet.
	_tap(game.hud.sheet.get_global_rect().get_center())
	assert_int(game.guides.current_step()).is_equal(0)
	_tap(game.hud.roll_button.get_global_rect().get_center())
	assert_bool(game.current.is_rolling).is_true()
	await game.throw_ended
	assert_int(game.guides.current_step()).is_equal(1)
	await await_millis(50)
	_tap(game.stage.die_rect(2).get_center())
	assert_bool(game.current.held[2]).is_true()
	assert_int(game.guides.current_step()).is_equal(2)
	game.guides.next()
	assert_bool(game.guides.book.is_seen(YatziGuides.BASICS)).is_true()
	assert_bool(game.can_process()).is_true()


func test_a_guide_holds_the_pause_button_back() -> void:
	var host := _host()
	var overlay := host.game.guides
	overlay.skip()
	var steps: Array[GuideStep] = [
		GuideStep.make("GUIDE_NEXT"),
		GuideStep.make("GUIDE_NEXT").task(host.renamed).anywhere(),
	]
	overlay.offer(&"only_this_test", steps)
	await await_millis(80)
	var pause := (host.get_node(^"%PauseButton") as Control).get_global_rect().get_center()
	_tap(pause)
	assert_bool(host.is_game_paused()).is_false()
	overlay.next()
	_tap(pause)
	assert_bool(host.is_game_paused()).is_false()
	overlay.skip()
	_tap(pause)
	assert_bool(host.is_game_paused()).is_true()


func test_a_game_without_a_host_has_guides_too() -> void:
	var game: GameRoot = auto_free(GameRoot.new())
	game.settings = _settings
	add_child(game)
	assert_bool(game.handle_back()).is_false()
	var steps: Array[GuideStep] = [GuideStep.make("GUIDE_NEXT")]
	assert_bool(game.guides.offer(&"any", steps)).is_true()
	assert_bool(game.handle_back()).is_true()
	assert_bool(game.guides.is_showing()).is_false()
