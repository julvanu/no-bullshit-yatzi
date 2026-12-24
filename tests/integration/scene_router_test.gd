extends GdUnitTestSuite
## SceneRouter flow tests with tiny fixture scenes (autoloads don't exist in test runs).

const SCENE_A := "res://tests/fixtures/router_a.tscn"
const SCENE_B := "res://tests/fixtures/router_b.tscn"
const LOADING := "res://ui/screens/loading/loading_screen.tscn"

var _router: SceneRouterService
var _container: Node


func before_test() -> void:
	_container = auto_free(Node.new())
	add_child(_container)
	var registry := SceneRegistry.new()
	registry.scenes = {
		&"a": SCENE_A,
		&"b": SCENE_B,
		&"loading": LOADING,
		&"broken": "res://tests/fixtures/does_not_exist.tscn",
	}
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


func test_go_to_shows_scene_with_params() -> void:
	var changed: Array[StringName] = []
	_router.scene_changed.connect(func(id: StringName) -> void: changed.append(id))
	assert_bool(_router.go_to(&"a", {"level": 2})).is_true()
	await _wait_until_idle()
	assert_str(String(_router.current_scene.name)).is_equal("RouterA")
	assert_int(_container.get_child_count()).is_equal(1)
	assert_dict(_router.current_params).is_equal({"level": 2})
	assert_array(changed).is_equal([&"a"])


func test_previous_scene_is_freed() -> void:
	_router.go_to(&"a")
	await _wait_until_idle()
	var first := _router.current_scene
	_router.go_to(&"b")
	await _wait_until_idle()
	await get_tree().process_frame
	assert_bool(is_instance_valid(first)).is_false()
	assert_int(_container.get_child_count()).is_equal(1)


func test_go_back_restores_previous_scene_and_params() -> void:
	_router.go_to(&"a", {"from": "menu"})
	await _wait_until_idle()
	_router.go_to(&"b")
	await _wait_until_idle()
	assert_bool(_router.can_go_back()).is_true()
	assert_bool(_router.go_back()).is_true()
	await _wait_until_idle()
	assert_str(String(_router.current_scene_id)).is_equal("a")
	assert_dict(_router.current_params).is_equal({"from": "menu"})
	assert_bool(_router.can_go_back()).is_false()


func test_loading_screen_is_shown_while_loading() -> void:
	_router.min_loading_screen_sec = 0.1
	var saw_loading_screen := false
	_router.go_to(&"a", {}, true)
	while _router.is_transitioning:
		if _container.get_child_count() > 0 and _container.get_child(0) is LoadingScreen:
			saw_loading_screen = true
		await get_tree().process_frame
	assert_bool(saw_loading_screen).is_true()
	assert_str(String(_router.current_scene.name)).is_equal("RouterA")


func test_showing_loading_screen_is_reused() -> void:
	_router.go_to(&"loading")
	await _wait_until_idle()
	var existing := _router.current_scene
	var saw_other_loading_screen := false
	_router.go_to(&"b", {}, true)
	while _router.is_transitioning:
		var child := _container.get_child(0) if _container.get_child_count() > 0 else null
		if child is LoadingScreen and child != existing:
			saw_other_loading_screen = true
		await get_tree().process_frame
	assert_bool(saw_other_loading_screen).is_false()
	assert_str(String(_router.current_scene.name)).is_equal("RouterB")


func test_second_request_during_transition_is_rejected() -> void:
	_router.fade_duration = 0.05
	assert_bool(_router.go_to(&"a")).is_true()
	assert_bool(_router.go_to(&"b")).is_false()
	await _wait_until_idle()
	assert_str(String(_router.current_scene_id)).is_equal("a")


func test_unknown_scene_is_rejected() -> void:
	assert_bool(_router.go_to(&"nope")).is_false()
	assert_bool(_router.is_transitioning).is_false()


func test_failed_load_keeps_current_scene() -> void:
	_router.go_to(&"a")
	await _wait_until_idle()
	var failed: Array[StringName] = []
	_router.load_failed.connect(func(id: StringName, _error: Error) -> void: failed.append(id))
	_router.go_to(&"broken")
	await _wait_until_idle()
	assert_array(failed).is_equal([&"broken"])
	assert_str(String(_router.current_scene_id)).is_equal("a")
	assert_bool(_router.is_transitioning).is_false()


func test_tree_is_unpaused_when_scene_changes() -> void:
	get_tree().paused = true
	_router.go_to(&"a")
	await _wait_until_idle()
	assert_bool(get_tree().paused).is_false()
