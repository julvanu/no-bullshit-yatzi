class_name SettingOption
extends VBoxContainer
## A labelled dropdown bound to a setting. [member values] are the stored values,
## [member labels] their display texts (translation keys work) in the same order. Hidden while
## the setting isn't registered, so a game-specific row only shows in games that use it.
##
## Tapping the button opens the choices right below the row as normal buttons, not in a popup
## window: on phones, Godot's dropdown popup could show no choices or ignore a tap whose finger
## moved a little.

## Width of the button and of the list of choices.
const WIDTH := 380.0
## Height of one choice: a full touch target.
const CHOICE_HEIGHT := 128.0
const APP_BUTTON := preload("res://ui/components/app_button.gd")

@export var key: StringName
## Label text; a translation key works.
@export var label_text := ""
@export var values: Array = []
## Untyped on purpose: the export of Godot 4.8 drops a scene's PackedStringArray properties and
## turns typed arrays into untyped ones (tools/export_check.sh guards this).
@export var labels: Array = []

var settings: SettingsService
## The button that shows the current choice and opens the list.
var button: Button
## Index of the current choice (-1: the stored value is not among [member values]).
var selected := -1

var _choices: VBoxContainer
var _choice_buttons: Array[Button] = []


func _ready() -> void:
	assert(values.size() == labels.size(), "SettingOption %s: values and labels differ" % key)
	var row := HBoxContainer.new()
	add_child(row)
	var name_label := Label.new()
	name_label.text = label_text
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	button = _make_button(ThemeBuilder.DROPDOWN_BUTTON)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(_toggle)
	row.add_child(button)
	_choices = VBoxContainer.new()
	_choices.size_flags_horizontal = Control.SIZE_SHRINK_END
	_choices.visible = false
	add_child(_choices)
	for i in labels.size():
		var choice := _make_button(&"SecondaryButton")
		choice.text = labels[i]
		choice.custom_minimum_size.y = CHOICE_HEIGHT
		choice.pressed.connect(choose.bind(i))
		_choices.add_child(choice)
		_choice_buttons.append(choice)
	_update_arrow()
	SettingBinding.bind_on_ready(self, settings)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and button != null:
		_update_arrow()


## Connects the row to a settings service and shows its current value.
func bind(new_settings: SettingsService) -> void:
	SettingBinding.rebind(settings, new_settings, _on_setting_changed)
	settings = new_settings
	visible = settings.has_key(key)
	if visible:
		_show(settings.get_value(key))


func is_open() -> bool:
	return _choices.visible


## The buttons of the choices, in the order of [member labels].
func choice_buttons() -> Array[Button]:
	return _choice_buttons.duplicate()


## Picks choice [param index]: stores its value and closes the list.
func choose(index: int) -> void:
	_choices.visible = false
	if settings != null:
		settings.set_value(key, values[index])
	else:
		_show(values[index])


func _toggle() -> void:
	_choices.visible = not _choices.visible


func _update_arrow() -> void:
	button.icon = get_theme_icon(&"arrow", &"OptionButton")


func _show(value: Variant) -> void:
	selected = values.find(value)
	button.text = labels[selected] if selected >= 0 else ""
	for i in _choice_buttons.size():
		_choice_buttons[i].theme_type_variation = (
			&"PrimaryButton" if i == selected else &"SecondaryButton"
		)


func _make_button(variation: StringName) -> Button:
	var made := APP_BUTTON.new() as Button
	made.theme_type_variation = variation
	made.custom_minimum_size.x = WIDTH
	return made


func _on_setting_changed(changed_key: StringName, value: Variant) -> void:
	if changed_key == key:
		_show(value)
