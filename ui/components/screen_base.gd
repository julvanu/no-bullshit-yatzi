class_name ScreenBase
extends Control
## Base class for full-screen UI screens shown by [SceneRouterService]. It handles "back"
## (Android back button via [signal EventBusService.back_requested], Escape / gamepad B via the
## [code]ui_cancel[/code] action) and plays a short enter animation.
## [br]Override [method on_back]; the default goes back in the router history.

## Fade and slide the screen in when it appears.
@export var animate_in := true

## Injected in tests; otherwise the autoloads are used.
var router: SceneRouterService
var event_bus: EventBusService

var _last_back_frame := -1


func _ready() -> void:
	if router == null:
		router = get_node_or_null(^"/root/SceneRouter") as SceneRouterService
	if event_bus == null:
		event_bus = get_node_or_null(^"/root/EventBus") as EventBusService
	if event_bus != null:
		event_bus.back_requested.connect(request_back)
	if animate_in:
		_play_enter_animation()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		request_back()


## Triggers [method on_back] at most once per frame, and only while the screen is visible and
## no scene transition is running.
func request_back() -> void:
	if not is_visible_in_tree():
		return
	if router != null and router.is_transitioning:
		return
	var frame := Engine.get_process_frames()
	if frame == _last_back_frame:
		return
	_last_back_frame = frame
	on_back()


## Called when the user asks to go back. Default: previous screen in the router history.
func on_back() -> void:
	if router != null and router.can_go_back():
		router.go_back()


func _play_enter_animation() -> void:
	modulate.a = 0.0
	position.y = 24.0
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(self, ^"modulate:a", 1.0, 0.25)
	tween.tween_property(self, ^"position:y", 0.0, 0.3)
