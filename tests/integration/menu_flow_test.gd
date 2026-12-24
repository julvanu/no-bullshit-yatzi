extends GdUnitTestSuite
## Main menu → settings → back, and main menu → credits → back, with the real registry.

var _router: SceneRouterService
var _container: Node


func before_test() -> void:
	_container = auto_free(Node.new())
	add_child(_container)
	_router = auto_free(SceneRouterService.new())
	_router.scene_parent = _container
	_router.fade_duration = 0.0
	_router.min_loading_screen_sec = 0.0
	add_child(_router)


func _wait_until_idle() -> void:
	var frames := 0
	while _router.is_transitioning and frames < 600:
		frames += 1
		await get_tree().process_frame


func _press(button_name: String) -> void:
	(_router.current_scene.get_node("%" + button_name) as Button).pressed.emit()
	await _wait_until_idle()


func test_menu_gets_router_injected() -> void:
	_router.go_to(&"main_menu")
	await _wait_until_idle()
	var menu := _router.current_scene as MainMenuScreen
	assert_object(menu).is_not_null()
	assert_object(menu.router).is_same(_router)


func test_settings_and_back() -> void:
	_router.go_to(&"main_menu")
	await _wait_until_idle()
	await _press("SettingsButton")
	assert_str(String(_router.current_scene_id)).is_equal("settings")
	await _press("BackButton")
	assert_str(String(_router.current_scene_id)).is_equal("main_menu")


func test_credits_and_back_via_back_request() -> void:
	_router.go_to(&"main_menu")
	await _wait_until_idle()
	await _press("CreditsButton")
	assert_str(String(_router.current_scene_id)).is_equal("credits")
	await get_tree().process_frame
	(_router.current_scene as ScreenBase).request_back()
	await _wait_until_idle()
	assert_str(String(_router.current_scene_id)).is_equal("main_menu")
