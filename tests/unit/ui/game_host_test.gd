extends GdUnitTestSuite
## GameHost drives the GameRoot contract: load → start, pause/resume, autosave.

const HostScene := preload("res://ui/screens/game_host/game_host.tscn")
const FakeGameScene := preload("res://tests/fixtures/fake_game.tscn")

var _save_game: SaveGameService
var _event_bus: EventBusService
var _router: FakeRouter


func before_test() -> void:
	_save_game = auto_free(SaveGameService.new())
	_save_game.save_dir = create_temp_dir("game_host/%d" % Time.get_ticks_usec())
	_event_bus = auto_free(EventBusService.new())
	_router = auto_free(FakeRouter.new())


func after_test() -> void:
	get_tree().paused = false


func _make_host() -> GameHost:
	var host: GameHost = HostScene.instantiate()
	host.game_scene = FakeGameScene
	host.router = _router
	host.save_game = _save_game
	host.event_bus = _event_bus
	auto_free(host)
	add_child(host)
	return host


func test_starts_game_without_save() -> void:
	var host := _make_host()
	var game := host.game as FakeGame
	assert_object(game).is_not_null()
	assert_array(Array(game.calls)).is_equal(["start"])
	assert_int(game.process_mode).is_equal(Node.PROCESS_MODE_PAUSABLE)


func test_loads_save_before_start() -> void:
	_save_game.save_slot(GameHost.SAVE_SLOT, {"value": 7})
	var game := _make_host().game as FakeGame
	assert_array(Array(game.calls)).is_equal(["load", "start"])
	assert_dict(game.loaded).is_equal({"value": 7})


func test_pause_and_resume() -> void:
	var host := _make_host()
	var game := host.game as FakeGame
	host.pause_game()
	assert_bool(get_tree().paused).is_true()
	assert_bool(host.is_game_paused()).is_true()
	assert_bool((host.get_node(^"%PauseOverlay") as PauseOverlay).is_open()).is_true()
	host.resume_game()
	assert_bool(get_tree().paused).is_false()
	assert_array(Array(game.calls)).is_equal(["start", "pause", "resume"])


func test_back_pauses_then_resumes() -> void:
	var host := _make_host()
	host.on_back()
	assert_bool(host.is_game_paused()).is_true()
	host.on_back()
	assert_bool(host.is_game_paused()).is_false()


func test_app_background_pauses_and_saves() -> void:
	var host := _make_host()
	(host.game as FakeGame).value = 42
	_event_bus.app_paused.emit()
	assert_bool(host.is_game_paused()).is_true()
	assert_dict(_save_game.load_slot(GameHost.SAVE_SLOT)).is_equal({"value": 42})


func test_exit_request_saves() -> void:
	var host := _make_host()
	(host.game as FakeGame).value = 5
	host.game.exit_requested.emit()
	assert_array(_router.asked).is_equal([GameHost.MAIN_MENU])
	assert_dict(_save_game.load_slot(GameHost.SAVE_SLOT)).is_equal({"value": 5})


func test_autosave_can_be_disabled() -> void:
	var host: GameHost = HostScene.instantiate()
	host.game_scene = FakeGameScene
	host.router = _router
	host.save_game = _save_game
	host.autosave = false
	auto_free(host)
	add_child(host)
	host.game.exit_requested.emit()
	assert_bool(_save_game.has_slot(GameHost.SAVE_SLOT)).is_false()


func test_passes_admin_mode_to_the_game() -> void:
	var settings: SettingsService = auto_free(SettingsService.new())
	settings.file_path = create_temp_dir("game_host_admin/%d" % Time.get_ticks_usec()).path_join(
		"settings.cfg"
	)
	settings.apply_to_engine = false
	add_child(settings)
	settings.admin_password_sha256 = "open sesame".sha256_text()
	settings.enable_admin_mode("open sesame")
	var host: GameHost = HostScene.instantiate()
	host.game_scene = FakeGameScene
	host.router = _router
	host.save_game = _save_game
	host.event_bus = _event_bus
	host.settings = settings
	auto_free(host)
	add_child(host)
	assert_bool(host.game.admin_mode).is_true()
	settings.set_value(SettingsService.ADMIN_MODE, false)
	assert_bool(host.game.admin_mode).is_false()


func test_back_goes_to_the_game_first() -> void:
	var host := _make_host()
	var game := host.game as FakeGame
	game.handles_back = true
	host.on_back()
	assert_array(Array(game.calls)).contains(["back"])
	assert_bool(host.is_game_paused()).is_false()
	game.handles_back = false
	host.on_back()
	assert_bool(host.is_game_paused()).is_true()
