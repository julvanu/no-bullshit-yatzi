class_name SceneRouterService
extends Node
## Scene changes with fade transitions, threaded (non-blocking) loading and an optional loading
## screen. Use the `SceneRouter` autoload:
## [codeblock]
## SceneRouter.go_to(&"main_menu")
## SceneRouter.go_to(&"game", {"level": 3}, true)   # with loading screen
## SceneRouter.go_back()
## [/codeblock]
## Scene ids map to files in the [SceneRegistry] (core/scenes/scene_registry.tres).
## The new scene can read its parameters in [code]_ready()[/code] from
## [member current_params]. Input is blocked while a transition runs, and the tree is unpaused
## when a new scene is shown.

## A transition to [param scene_id] began.
signal transition_started(scene_id: StringName)
## [param scene_id] is now the current scene (its _ready has run).
signal scene_changed(scene_id: StringName)
## Loading [param scene_id] failed; the previous scene stays.
signal load_failed(scene_id: StringName, error: Error)

const LOADING_SCREEN_ID := &"loading"
const DEFAULT_REGISTRY_PATH := "res://core/scenes/scene_registry.tres"
const FADE_LAYER := 128

## Scene id → path. Defaults to [constant DEFAULT_REGISTRY_PATH].
var registry: SceneRegistry
## Node the scenes are added to. Defaults to the tree root; tests use their own node.
var scene_parent: Node
## Color of the fade overlay. Transparent (the default) means the app's current background,
## which follows the dark mode setting.
var fade_color := Color.TRANSPARENT
var fade_duration := 0.25
## Minimum time the loading screen stays visible, so it doesn't just flicker.
var min_loading_screen_sec := 0.6
## Load sub-resources on extra threads (faster for very large scenes). Off by default: in
## Godot 4.8 it leaks one object at exit ("ObjectDB instance was leaked" warning).
var use_sub_threads := false
## Optional logger; defaults to the `Log` autoload.
var logger: LogService

var current_scene: Node
var current_scene_id: StringName = &""
var current_params: Dictionary = {}
var is_transitioning := false

var _history: Array[Dictionary] = []
var _fade_rect: ColorRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if registry == null:
		registry = (load(DEFAULT_REGISTRY_PATH) as SceneRegistry).duplicate() as SceneRegistry
	if logger == null:
		logger = get_node_or_null(^"/root/Log") as LogService
	_build_fade_overlay()


## Adds or replaces a scene id at runtime.
func register(id: StringName, path: String) -> void:
	registry.scenes[id] = path


func has_scene(id: StringName) -> bool:
	return registry != null and registry.has_scene(id)


## Starts loading a scene in the background without showing it (for example the level while
## the menu is open). A later [method go_to] then finishes quickly.
func preload_scene(id: StringName) -> void:
	if has_scene(id):
		ResourceLoader.load_threaded_request(
			registry.get_path_for(id), "PackedScene", use_sub_threads
		)


## Switches to [param id]. Returns false if the id is unknown or a transition is running.
## The current scene is remembered for [method go_back].
func go_to(id: StringName, params: Dictionary = {}, with_loading_screen := false) -> bool:
	if not _can_start(id):
		return false
	if current_scene_id != &"":
		_history.append({"id": current_scene_id, "params": current_params})
	_transition(id, params, with_loading_screen)
	return true


## Returns to the previous scene (with its parameters). Returns false if there is none.
func go_back(with_loading_screen := false) -> bool:
	if _history.is_empty():
		return false
	var entry: Dictionary = _history.back()
	var id: StringName = entry["id"]
	if not _can_start(id):
		return false
	_history.pop_back()
	_transition(id, entry["params"] as Dictionary, with_loading_screen)
	return true


func can_go_back() -> bool:
	return not _history.is_empty()


## Forgets the back history (for example after returning to the main menu).
func clear_history() -> void:
	_history.clear()


func _can_start(id: StringName) -> bool:
	if is_transitioning:
		push_warning("SceneRouter: transition already running, ignoring '%s'." % id)
		return false
	if not has_scene(id):
		push_error("SceneRouter: unknown scene id '%s'." % id)
		return false
	return true


func _transition(id: StringName, params: Dictionary, with_loading_screen: bool) -> void:
	is_transitioning = true
	transition_started.emit(id)
	var path := registry.get_path_for(id)
	var request_error := ResourceLoader.load_threaded_request(path, "PackedScene", use_sub_threads)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP

	# A loading screen that is already showing (e.g. the boot screen) is reused without a fade.
	var loading_screen: LoadingScreen = null
	if with_loading_screen:
		loading_screen = _current_scene() as LoadingScreen
	var shown_at_msec := Time.get_ticks_msec()
	if loading_screen == null:
		await _fade_to(1.0)
		if with_loading_screen and has_scene(LOADING_SCREEN_ID):
			var packed_loading := load(registry.get_path_for(LOADING_SCREEN_ID)) as PackedScene
			loading_screen = packed_loading.instantiate() as LoadingScreen
			_show(loading_screen)
			shown_at_msec = Time.get_ticks_msec()
			await _fade_to(0.0)

	var packed: PackedScene = null
	if request_error == OK:
		packed = await _wait_for_load(path, loading_screen)
	if packed == null:
		_finish_failed(id, request_error if request_error != OK else ERR_CANT_OPEN)
		return

	if loading_screen != null:
		loading_screen.set_progress(1.0)
		var remaining := min_loading_screen_sec - (Time.get_ticks_msec() - shown_at_msec) / 1000.0
		if remaining > 0.0:
			await get_tree().create_timer(remaining, true, false, true).timeout
		await _fade_to(1.0)

	current_scene_id = id
	current_params = params
	get_tree().paused = false
	_show(packed.instantiate())
	_info("Scene changed: %s" % id)
	scene_changed.emit(id)
	await _fade_to(0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	is_transitioning = false


func _wait_for_load(path: String, loading_screen: LoadingScreen) -> PackedScene:
	var progress: Array = []
	while true:
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		match status:
			ResourceLoader.THREAD_LOAD_LOADED:
				return ResourceLoader.load_threaded_get(path) as PackedScene
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				if loading_screen != null and not progress.is_empty():
					loading_screen.set_progress(progress[0] as float)
				await get_tree().process_frame
			_:
				return null
	return null


func _current_scene() -> Node:
	if current_scene == null and _parent() == get_tree().root:
		current_scene = get_tree().current_scene
	return current_scene if is_instance_valid(current_scene) else null


func _show(scene: Node) -> void:
	var parent := _parent()
	if _current_scene() != null:
		if current_scene.get_parent() == parent:
			parent.remove_child(current_scene)
		current_scene.queue_free()
	# Screens with a `router` property get this router injected, so they also work without the
	# autoload (tests, several routers).
	if &"router" in scene and scene.get(&"router") == null:
		scene.set(&"router", self)
	parent.add_child(scene)
	if parent == get_tree().root:
		get_tree().current_scene = scene
	current_scene = scene


func _finish_failed(id: StringName, error: Error) -> void:
	var message := "SceneRouter: loading '%s' failed (%s)." % [id, error_string(error)]
	if logger != null:
		logger.error(message, &"SceneRouter")
	else:
		push_error(message)
	load_failed.emit(id, error)
	await _fade_to(0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	is_transitioning = false


func _fade_to(alpha: float) -> void:
	var color := fade_color if fade_color.a > 0.0 else RenderingServer.get_default_clear_color()
	_fade_rect.color = Color(color, _fade_rect.color.a)
	if fade_duration <= 0.0:
		_fade_rect.color.a = alpha
		return
	var tween := create_tween()
	tween.tween_property(_fade_rect, "color:a", alpha, fade_duration)
	await tween.finished


func _parent() -> Node:
	return scene_parent if scene_parent != null else get_tree().root


func _build_fade_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.name = "FadeLayer"
	layer.layer = FADE_LAYER
	add_child(layer)
	_fade_rect = ColorRect.new()
	_fade_rect.name = "Fade"
	_fade_rect.color = Color.TRANSPARENT
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade_rect)


func _info(message: String) -> void:
	if logger != null:
		logger.info(message, &"SceneRouter")
