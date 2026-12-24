class_name GuideCard
extends PanelContainer
## The card of a guide ([GuideOverlay]): the step's text, its number, "Skip" and "Next".

signal next_requested
signal skip_requested

const WIDTH := 900.0

var _counter := UiKit.left_label("", &"MutedLabel", false)
var _text := UiKit.left_label("", &"HeadingLabel")
var _next := UiKit.button("GUIDE_NEXT", &"PrimaryButton")
var _skip := UiKit.button("GUIDE_SKIP", &"SecondaryButton")


func _init() -> void:
	theme_type_variation = &"CardPanel"
	_skip.name = "Skip"
	_skip.pressed.connect(skip_requested.emit)
	_next.name = "Next"
	_next.pressed.connect(next_requested.emit)
	var buttons := UiKit.row(20)
	for button: AppButton in [_skip, _next]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(button)
	var layout := UiKit.column(18)
	for part: Control in [_counter, _text, buttons]:
		layout.add_child(part)
	add_child(layout)


## Shows step [param index] of [param count] with the translation key [param text_key].
func show_step(text_key: String, index: int, count: int) -> void:
	_text.text = text_key
	_counter.text = "%d / %d" % [index + 1, count]
	_counter.visible = count > 1
	_next.text = "GUIDE_DONE" if index == count - 1 else "GUIDE_NEXT"


## Lets keyboard and gamepad press "Next" (without a focus ring on touch screens).
func focus_next() -> void:
	_next.grab_focus(true)
