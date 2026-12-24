class_name SettingToggle
extends CheckButton
## A switch bound to a bool setting. [member Button.text] is the label (a translation key works).

@export var key: StringName

var settings: SettingsService


func _ready() -> void:
	toggled.connect(_on_toggled)
	SettingBinding.bind_on_ready(self, settings)


## Connects the row to a settings service and shows its current value.
func bind(new_settings: SettingsService) -> void:
	SettingBinding.rebind(settings, new_settings, _on_setting_changed)
	settings = new_settings
	var on: bool = settings.get_value(key)
	set_pressed_no_signal(on)


func _on_toggled(on: bool) -> void:
	if settings != null:
		settings.set_value(key, on)


func _on_setting_changed(changed_key: StringName, value: Variant) -> void:
	if changed_key == key:
		var on: bool = value
		set_pressed_no_signal(on)
