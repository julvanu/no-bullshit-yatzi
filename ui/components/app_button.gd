class_name AppButton
extends Button
## The template's standard button: plays the UI click sound, gives a short haptic tick and a
## small press animation. Style it with [member Control.theme_type_variation]
## ([code]PrimaryButton[/code], [code]SecondaryButton[/code] or none).

const PRESS_SCALE := Vector2(0.96, 0.96)

## Its own sound instead of the click of the app ([member AudioService.click_sound]).
@export var click_sound: AudioStream
@export var haptic := true

## Injected in tests; otherwise the autoloads are used.
var audio: AudioService
var platform: PlatformService

var _tween: Tween


func _ready() -> void:
	if audio == null:
		audio = get_node_or_null(^"/root/Audio") as AudioService
	if platform == null:
		platform = get_node_or_null(^"/root/Platform") as PlatformService
	pivot_offset_ratio = Vector2(0.5, 0.5)
	button_down.connect(_animate_scale.bind(PRESS_SCALE))
	button_up.connect(_animate_scale.bind(Vector2.ONE))
	pressed.connect(_on_pressed)


func _on_pressed() -> void:
	if audio != null and click_sound != null:
		audio.play_ui(click_sound)
	elif audio != null:
		audio.play_click()
	if haptic and platform != null:
		platform.vibrate(12)


func _animate_scale(target: Vector2) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, ^"scale", target, 0.08)
