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


func test_the_menu_offers_a_downloaded_update_without_covering_anything() -> void:
	var platform: FakePlatform = auto_free(FakePlatform.new())
	var folder := create_temp_dir("menu_update/%d" % Time.get_ticks_usec())
	var updates: UpdatesService = auto_free(UpdatesService.new())
	var updater := FakeUpdater.create(folder, platform)
	updates.updater = updater
	add_child(updates)
	var screen: SubViewport = auto_free(SubViewport.new())
	screen.size = Vector2i(1080, 1920)
	add_child(screen)
	var settings: SettingsService = auto_free(SettingsService.new())
	settings.file_path = folder.path_join("settings.cfg")
	settings.apply_to_engine = false
	add_child(settings)
	settings.set_value(SettingsService.GUIDES_SEEN, PackedStringArray([YatziGuides.SOUNDS]))
	var menu := (load("res://game/menu/yatzi_menu.tscn") as PackedScene).instantiate() as YatziMenu
	menu.settings = settings
	menu.updates = updates
	screen.add_child(menu)
	var button := menu.get_node("%UpdateButton") as Button
	assert_bool(button.visible).is_false()

	updater.publish(2)
	await updater.finish_download()
	for i in 4:
		await get_tree().process_frame
	assert_bool(button.is_visible_in_tree()).is_true()
	# The hint about Android's question comes once, and back only closes the hint.
	assert_bool(menu.guides.is_showing()).is_true()
	menu.on_back()
	assert_bool(menu.guides.is_showing()).is_false()
	var tray := menu.stage.table_rect()
	assert_bool(Rect2(0, 0, 1080, 1920).encloses(button.get_global_rect())).is_true()
	assert_bool(tray.intersects(button.get_global_rect())).is_false()

	button.pressed.emit()
	assert_array(platform.installs).contains_exactly([updater.apk_path])
