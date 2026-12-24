extends GdUnitTestSuite
## Guards the app's scene registry and boot setup.


func test_registry_paths_exist() -> void:
	var registry := load(SceneRouterService.DEFAULT_REGISTRY_PATH) as SceneRegistry
	assert_object(registry).is_not_null()
	for id: StringName in registry.scenes:
		var path := registry.get_path_for(id)
		(
			assert_bool(ResourceLoader.exists(path))
			. override_failure_message("Scene '%s' points to a missing file: %s" % [id, path])
			. is_true()
		)


func test_registry_has_template_scenes() -> void:
	var registry := load(SceneRouterService.DEFAULT_REGISTRY_PATH) as SceneRegistry
	assert_bool(registry.has_scene(SceneRouterService.LOADING_SCREEN_ID)).is_true()
	assert_bool(registry.has_scene(BootScreen.FIRST_SCENE)).is_true()


func test_main_scene_is_boot_screen_and_a_loading_screen() -> void:
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	var boot: Node = auto_free((load(main_scene) as PackedScene).instantiate())
	assert_bool(boot is BootScreen).is_true()
	assert_bool(boot is LoadingScreen).is_true()
