class_name UpdateSection
extends VBoxContainer
## Settings rows for sideload updates (ADR 0005): shows the running version and one button that
## walks through check → download → install with an [AppUpdater]. Only builds published by CI
## on Android support updates; elsewhere [method is_supported] is false and [SettingsPanel]
## hides the section.
##
## Before the first install a short hint explains Android's "install unknown apps" question
## (first-time guide, ADR 0003). It never blocks: the install button is right below it.

## Settings key: whether the install hint was shown and used once.
const INSTALL_HINT_SEEN := &"updates/install_hint_seen"
const _BYTES_PER_MB := 1024.0 * 1024.0

## Injected in tests; otherwise the one of the `Updates` autoload, or its own without that.
var updater: AppUpdater
## Injected in tests or via [method bind]; otherwise the `Settings` autoload.
var settings: SettingsService
var version_label: Label
var status_label: Label
var hint_label: Label
var progress_bar: ProgressBar
var action_button: Button
var automatic_toggle := SettingToggle.new()


func _ready() -> void:
	add_theme_constant_override(&"separation", 16)
	var updates := get_node_or_null(^"/root/Updates") as UpdatesService
	if updater == null and updates != null:
		updater = updates.updater
	if updater == null:
		updater = AppUpdater.new()
	if updater.get_parent() == null:
		add_child(updater)
	updater.state_changed.connect(_on_state_changed)
	_build_rows()
	SettingBinding.bind_on_ready(self, settings)
	_refresh()


func _process(_delta: float) -> void:
	progress_bar.value = updater.get_progress()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and action_button != null:
		_refresh()


## Whether this build can update itself (published by CI, running on Android).
func is_supported() -> bool:
	return updater != null and updater.is_supported()


## Connects the section to a settings service (stores whether the install hint was seen).
func bind(new_settings: SettingsService) -> void:
	settings = new_settings
	if not settings.has_key(INSTALL_HINT_SEEN):
		settings.register(INSTALL_HINT_SEEN, false)
	if action_button != null:
		_refresh()


## Does the next step for the current state: check, download or install.
func press_action() -> void:
	match updater.state:
		AppUpdater.State.AVAILABLE:
			updater.download()
		AppUpdater.State.READY:
			if updater.install() == OK and settings != null:
				settings.set_value(INSTALL_HINT_SEEN, true)
			_refresh()
		_:
			if not updater.is_busy():
				updater.check()


func _build_rows() -> void:
	var header := Label.new()
	header.theme_type_variation = ThemeBuilder.MUTED_LABEL
	header.text = "SETTINGS_UPDATES"
	add_child(header)
	version_label = _data_label()
	status_label = _data_label()
	status_label.theme_type_variation = ThemeBuilder.MUTED_LABEL
	progress_bar = ProgressBar.new()
	progress_bar.max_value = 1.0
	progress_bar.step = 0.001
	progress_bar.show_percentage = false
	add_child(progress_bar)
	hint_label = Label.new()
	hint_label.text = "UPDATE_INSTALL_HINT"
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(hint_label)
	action_button = AppButton.new()
	action_button.theme_type_variation = ThemeBuilder.SECONDARY_BUTTON
	action_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	action_button.pressed.connect(press_action)
	add_child(action_button)
	automatic_toggle.key = SettingsService.AUTOMATIC_UPDATES
	automatic_toggle.text = "SETTINGS_AUTOMATIC_UPDATES"
	automatic_toggle.settings = settings
	add_child(automatic_toggle)


func _data_label() -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	return label


func _refresh() -> void:
	var state := updater.state
	var version := ProjectSettings.get_setting("application/config/version", "") as String
	version_label.text = tr("UPDATE_CURRENT_VERSION") % [version, updater.current_build]
	var downloading := state in [AppUpdater.State.DOWNLOADING, AppUpdater.State.VERIFYING]
	progress_bar.visible = downloading
	set_process(downloading)
	var hint_seen := settings != null and settings.get_value(INSTALL_HINT_SEEN) as bool
	hint_label.visible = state == AppUpdater.State.READY and not hint_seen
	action_button.disabled = updater.is_busy()
	action_button.theme_type_variation = (
		ThemeBuilder.PRIMARY_BUTTON
		if state in [AppUpdater.State.AVAILABLE, AppUpdater.State.READY]
		else ThemeBuilder.SECONDARY_BUTTON
	)
	status_label.text = _status_text(state)
	action_button.text = _action_text(state)


func _status_text(state: AppUpdater.State) -> String:
	match state:
		AppUpdater.State.CHECKING:
			return tr("UPDATE_CHECKING")
		AppUpdater.State.UP_TO_DATE:
			return tr("UPDATE_UP_TO_DATE")
		AppUpdater.State.AVAILABLE, AppUpdater.State.DOWNLOADING, AppUpdater.State.READY:
			return tr("UPDATE_AVAILABLE") % [updater.manifest.version, updater.manifest.build]
		AppUpdater.State.VERIFYING:
			return tr("UPDATE_VERIFYING")
		AppUpdater.State.FAILED:
			return tr(updater.error_key)
	return ""


func _action_text(state: AppUpdater.State) -> String:
	match state:
		AppUpdater.State.AVAILABLE:
			return tr("UPDATE_DOWNLOAD") % (updater.manifest.size / _BYTES_PER_MB)
		AppUpdater.State.DOWNLOADING, AppUpdater.State.VERIFYING:
			return tr("UPDATE_DOWNLOADING")
		AppUpdater.State.READY:
			return tr("UPDATE_INSTALL")
	return tr("UPDATE_CHECK")


func _on_state_changed(_state: AppUpdater.State) -> void:
	_refresh()
