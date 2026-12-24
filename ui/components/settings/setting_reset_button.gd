class_name SettingResetButton
extends AppButton
## A button that sets one setting back to its default, for example "Show guides again" (the
## game's list of guides seen). Hidden while the setting isn't registered (the game has none);
## disabled, showing [member done_text], while the setting already has its default value.

@export var key: StringName
## Text while there is nothing to reset (a translation key works).
@export var done_text := ""

var settings: SettingsService

var _label := ""


func _ready() -> void:
	super()
	_label = text
	pressed.connect(_reset)
	visible = false
	SettingBinding.bind_on_ready(self, settings)


## Connects the button to a settings service.
func bind(new_settings: SettingsService) -> void:
	SettingBinding.rebind(settings, new_settings, _on_setting_changed)
	settings = new_settings
	_refresh()


func _reset() -> void:
	if settings != null and settings.has_key(key):
		settings.set_value(key, settings.get_default(key))


func _on_setting_changed(changed_key: StringName, _value: Variant) -> void:
	if changed_key == key:
		_refresh()


func _refresh() -> void:
	visible = settings != null and settings.has_key(key)
	if not visible:
		return
	var at_default: bool = settings.get_value(key) == settings.get_default(key)
	disabled = at_default
	text = done_text if at_default and done_text != "" else _label
