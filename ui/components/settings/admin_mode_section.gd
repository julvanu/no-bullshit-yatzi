class_name AdminModeSection
extends VBoxContainer
## Settings rows for admin mode ([constant SettingsService.ADMIN_MODE]): a switch that asks for
## the admin password before it turns on. Switching it off needs no password. While admin mode
## is on, the game unlocks everything a player would otherwise have to earn.

## Shown after the last unlock attempt; empty when there is nothing to say.
var message := ""

var settings: SettingsService
var toggle: CheckButton
var password_edit: LineEdit
var unlock_button: Button

var _password_row: HBoxContainer
var _message_label: Label


func _ready() -> void:
	add_theme_constant_override(&"separation", 16)
	var header := Label.new()
	header.theme_type_variation = ThemeBuilder.MUTED_LABEL
	header.text = "SETTINGS_ADMIN"
	add_child(header)
	toggle = CheckButton.new()
	toggle.text = "SETTINGS_ADMIN_MODE"
	toggle.toggled.connect(_on_toggled)
	add_child(toggle)
	_password_row = HBoxContainer.new()
	_password_row.add_theme_constant_override(&"separation", 16)
	_password_row.visible = false
	add_child(_password_row)
	password_edit = LineEdit.new()
	password_edit.secret = true
	password_edit.placeholder_text = "SETTINGS_ADMIN_PASSWORD"
	password_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
	password_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	password_edit.text_submitted.connect(_on_password_submitted)
	_password_row.add_child(password_edit)
	unlock_button = AppButton.new()
	unlock_button.theme_type_variation = ThemeBuilder.SECONDARY_BUTTON
	unlock_button.text = "SETTINGS_ADMIN_UNLOCK"
	unlock_button.pressed.connect(submit_password)
	_password_row.add_child(unlock_button)
	_message_label = Label.new()
	_message_label.theme_type_variation = ThemeBuilder.MUTED_LABEL
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message_label.visible = false
	add_child(_message_label)
	SettingBinding.bind_on_ready(self, settings)


## Connects the section to a settings service and shows the current state.
func bind(new_settings: SettingsService) -> void:
	SettingBinding.rebind(settings, new_settings, _on_setting_changed)
	settings = new_settings
	visible = settings.has_admin_mode()
	_show(settings.is_admin_mode())


## Whether the password field is showing (admin mode was asked for but is not on yet).
func is_asking_password() -> bool:
	return _password_row.visible


## Tries the password in the field: turns admin mode on, or says it was wrong.
func submit_password() -> void:
	if settings == null:
		return
	var ok := settings.enable_admin_mode(password_edit.text)
	password_edit.clear()
	if ok:
		_ask_password(false)
		_set_message("SETTINGS_ADMIN_ENABLED")
	else:
		_set_message("SETTINGS_ADMIN_WRONG_PASSWORD")
		password_edit.grab_focus()


func _show(on: bool) -> void:
	toggle.set_pressed_no_signal(on)
	if on:
		_ask_password(false)


func _ask_password(ask: bool) -> void:
	_password_row.visible = ask
	if ask:
		password_edit.clear()
		password_edit.grab_focus()
	else:
		password_edit.release_focus()


func _set_message(text: String) -> void:
	message = text
	_message_label.text = text
	_message_label.visible = text != ""


func _on_toggled(on: bool) -> void:
	if settings == null:
		return
	if not on:
		_ask_password(false)
		_set_message("")
		settings.set_value(SettingsService.ADMIN_MODE, false)
		return
	if settings.is_admin_mode():
		return
	# The switch only shows "on" once the password was accepted.
	toggle.set_pressed_no_signal(false)
	_set_message("")
	_ask_password(not _password_row.visible)


func _on_password_submitted(_text: String) -> void:
	submit_password()


func _on_setting_changed(changed_key: StringName, value: Variant) -> void:
	if changed_key == SettingsService.ADMIN_MODE:
		var on: bool = value
		_show(on)
		if not on:
			_set_message("")
