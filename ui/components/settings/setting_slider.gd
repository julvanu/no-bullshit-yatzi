class_name SettingSlider
extends VBoxContainer
## A labelled slider bound to a float setting (for example a volume). Shows the value in percent.

@export var key: StringName
## Label text; a translation key works.
@export var label_text := ""
@export var min_value := 0.0
@export var max_value := 1.0
@export var step := 0.05

var settings: SettingsService
var slider: HSlider

var _value_label: Label


func _ready() -> void:
	add_theme_constant_override(&"separation", 8)
	var header := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = label_text
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name_label)
	_value_label = Label.new()
	_value_label.theme_type_variation = ThemeBuilder.MUTED_LABEL
	_value_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	header.add_child(_value_label)
	add_child(header)
	slider = HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.custom_minimum_size.y = 72
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(_on_slider_changed)
	add_child(slider)
	SettingBinding.bind_on_ready(self, settings)


## Connects the row to a settings service and shows its current value.
func bind(new_settings: SettingsService) -> void:
	SettingBinding.rebind(settings, new_settings, _on_setting_changed)
	settings = new_settings
	var value: float = settings.get_value(key)
	_show(value)


func _show(value: float) -> void:
	slider.set_value_no_signal(value)
	_value_label.text = "%d %%" % roundi(value * 100.0)


func _on_slider_changed(value: float) -> void:
	_value_label.text = "%d %%" % roundi(value * 100.0)
	if settings != null:
		settings.set_value(key, value)


func _on_setting_changed(changed_key: StringName, value: Variant) -> void:
	if changed_key == key:
		var number: float = value
		_show(number)
