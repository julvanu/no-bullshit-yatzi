extends GdUnitTestSuite
## Main menu → game → exit → main menu, with a fake game behind the real GameHost.

var _router: SceneRouterService
var _container: Node


func before_test() -> void:
	_container = auto_free(Node.new())
	add_child(_container)
	var registry: SceneRegistry = (
		(load(SceneRouterService.DEFAULT_REGISTRY_PATH) as SceneRegistry).duplicate()
	)
	registry.scenes[&"game"] = "res://tests/fixtures/fake_game_host.tscn"
	_router = auto_free(SceneRouterService.new())
	_router.registry = registry
	_router.scene_parent = _container
	_router.fade_duration = 0.0
	_router.min_loading_screen_sec = 0.0
	add_child(_router)


func after_test() -> void:
	get_tree().paused = false


func _wait_until_idle() -> void:
	var frames := 0
	while _router.is_transitioning and frames < 600:
		frames += 1
		await get_tree().process_frame


func test_menu_to_game_and_back() -> void:
	_router.go_to(&"main_menu")
	await _wait_until_idle()
	(_router.current_scene.get_node(^"%PlayButton") as Button).pressed.emit()
	await _wait_until_idle()
	assert_str(String(_router.current_scene_id)).is_equal("game")
	var host := _router.current_scene as GameHost
	assert_object(host.router).is_same(_router)
	assert_array(Array((host.game as FakeGame).calls)).contains(["start"])

	host.pause_game()
	host.exit_to_menu()
	await _wait_until_idle()
	assert_str(String(_router.current_scene_id)).is_equal("main_menu")
	assert_bool(get_tree().paused).is_false()
	assert_bool(_router.can_go_back()).is_false()


func test_finished_returns_result_to_menu() -> void:
	_router.go_to(&"game")
	await _wait_until_idle()
	(_router.current_scene as GameHost).game.finished.emit({"score": 3})
	await _wait_until_idle()
	assert_str(String(_router.current_scene_id)).is_equal("main_menu")
	assert_dict(_router.current_params).is_equal({"result": {"score": 3}})
