class_name SettingsService
extends Node
## Persistent user settings, stored as a ConfigFile at [member file_path]. Use the `Settings`
## autoload:
## [codeblock]
## var volume: float = Settings.get_value(SettingsService.MUSIC_VOLUME)
## Settings.set_value(SettingsService.VIBRATION, false)
## Settings.changed.connect(_on_setting_changed)
## [/codeblock]
## Keys have the form "section/name". The template's keys are the constants below; a game
## registers its own with [method register], at any time: values stored on disk for a key that
## is registered later are kept and applied when it is registered.
## Changes are written to disk shortly after the last change, and immediately when the app
## is paused or closed.

## Emitted after a value changed (not when it's set to the value it already has).
signal changed(key: StringName, value: Variant)

const MASTER_VOLUME := &"audio/master_volume"
const MUSIC_VOLUME := &"audio/music_volume"
const SFX_VOLUME := &"audio/sfx_volume"
const UI_VOLUME := &"audio/ui_volume"
## Locale code such as "de" or "en"; "" follows the device language.
const LOCALE := &"general/locale"
const VIBRATION := &"general/vibration"
## Frame rate cap; 0 means unlimited (VSync still applies).
const MAX_FPS := &"display/max_fps"
## Dark look of the whole app; off is the light look ([ThemeSwitch]).
const DARK_MODE := &"display/dark_mode"
## Look for new sideload builds and download them without being asked ([UpdatesService]).
const AUTOMATIC_UPDATES := &"updates/automatic"
const SHOW_FPS := &"debug/show_fps"
## Ids of the in-game guides the player has seen ([GuideBook]). Its default (none) shows every
## guide again.
const GUIDES_SEEN := &"guide/seen"
## Admin mode: the game unlocks everything a player would otherwise have to earn. Only
## [method enable_admin_mode] with the right password should switch it on.
const ADMIN_MODE := &"admin/enabled"
## SHA-256 of the admin password; empty: no admin mode, and the settings don't show it. This
## repository is public and a short password is quickly guessed from its hash, so use a long
## random one that is used nowhere else.
const ADMIN_PASSWORD_SHA256 := ""

const SAVE_DELAY_SEC := 0.5
## Supported UI languages; the first one is the fallback for other device languages.
const SUPPORTED_LOCALES: PackedStringArray = ["en", "de"]

var file_path := "user://settings.cfg"
## Apply engine-level settings (locale, FPS cap, dark mode). Tests switch it off.
var apply_to_engine := true
## Tests set their own.
var admin_password_sha256 := ADMIN_PASSWORD_SHA256

var _defaults: Dictionary[StringName, Variant] = {}
var _values: Dictionary[StringName, Variant] = {}
## Values read from disk for keys that aren't registered (yet). Kept so they survive saving.
var _unregistered: Dictionary[StringName, Variant] = {}
var _dirty := false
var _save_timer: Timer


func _init() -> void:
	register(MASTER_VOLUME, 1.0)
	register(MUSIC_VOLUME, 0.8)
	register(SFX_VOLUME, 1.0)
	register(UI_VOLUME, 1.0)
	register(LOCALE, "")
	register(VIBRATION, true)
	register(MAX_FPS, 60)
	register(DARK_MODE, true)
	register(SHOW_FPS, false)
	register(AUTOMATIC_UPDATES, true)
	register(GUIDES_SEEN, PackedStringArray())
	register(ADMIN_MODE, false)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = SAVE_DELAY_SEC
	_save_timer.timeout.connect(flush)
	add_child(_save_timer)
	load_from_disk()
	for key in _defaults:
		_apply(key, get_value(key))


func _notification(what: int) -> void:
	if (
		what
		in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE]
	):
		flush()


## Declares a setting and its default value. The default's type is the setting's type.
func register(key: StringName, default_value: Variant) -> void:
	assert(String(key).contains("/"), "Setting keys look like 'section/name': %s" % key)
	_defaults[key] = default_value
	if _unregistered.has(key):
		var coerced: Variant = _coerce(default_value, _unregistered[key])
		_unregistered.erase(key)
		if coerced != null and coerced != default_value:
			_values[key] = coerced


func has_key(key: StringName) -> bool:
	return _defaults.has(key)


func get_value(key: StringName) -> Variant:
	if not _defaults.has(key):
		push_error("Unknown setting: %s" % key)
		return null
	return _values.get(key, _defaults[key])


func get_default(key: StringName) -> Variant:
	return _defaults.get(key)


## Sets a value. Returns false (and changes nothing) for unknown keys or a wrong value type.
## An int is accepted for a float setting.
func set_value(key: StringName, value: Variant) -> bool:
	if not _defaults.has(key):
		push_error("Unknown setting: %s" % key)
		return false
	var coerced: Variant = _coerce(_defaults[key], value)
	if coerced == null:
		push_error("Wrong type for setting %s: %s" % [key, type_string(typeof(value))])
		return false
	if get_value(key) == coerced:
		return true
	if coerced == _defaults[key]:
		_values.erase(key)
	else:
		_values[key] = coerced
	_dirty = true
	_apply(key, coerced)
	changed.emit(key, coerced)
	if _save_timer != null and _save_timer.is_inside_tree():
		_save_timer.start()
	return true


## Whether this build has an admin mode at all.
func has_admin_mode() -> bool:
	return admin_password_sha256 != ""


func is_admin_password(password: String) -> bool:
	return has_admin_mode() and password.strip_edges().sha256_text() == admin_password_sha256


func is_admin_mode() -> bool:
	return get_value(ADMIN_MODE) as bool


## Switches admin mode on if [param password] is right. Returns whether admin mode is on.
## Switching it off needs no password: [code]set_value(ADMIN_MODE, false)[/code].
func enable_admin_mode(password: String) -> bool:
	if not is_admin_password(password):
		return false
	set_value(ADMIN_MODE, true)
	return true


## Restores every setting to its default value.
func reset_to_defaults() -> void:
	for key: StringName in _values.keys():
		set_value(key, _defaults[key])


## Reads [member file_path]. Missing file: defaults. Unreadable file or wrong value types:
## those entries fall back to their defaults.
func load_from_disk() -> Error:
	_values.clear()
	_unregistered.clear()
	var cfg := ConfigFile.new()
	var err := cfg.load(file_path)
	if err == ERR_FILE_NOT_FOUND:
		return OK
	if err != OK:
		push_warning("Could not read settings (%s), using defaults." % error_string(err))
		return err
	for section in cfg.get_sections():
		for name_in_section in cfg.get_section_keys(section):
			var key := StringName("%s/%s" % [section, name_in_section])
			var stored: Variant = cfg.get_value(section, name_in_section)
			if not _defaults.has(key):
				_unregistered[key] = stored
				continue
			var coerced: Variant = _coerce(_defaults[key], stored)
			if coerced != null and coerced != _defaults[key]:
				_values[key] = coerced
	return OK


## Writes the non-default values to disk now (atomically via a temporary file).
func save_to_disk() -> Error:
	var cfg := ConfigFile.new()
	for key in _unregistered:
		cfg.set_value(_section(key), _name_in_section(key), _unregistered[key])
	for key in _values:
		cfg.set_value(_section(key), _name_in_section(key), _values[key])
	var tmp_path := file_path + ".tmp"
	var err := cfg.save(tmp_path)
	if err == OK:
		err = DirAccess.rename_absolute(tmp_path, file_path)
	if err != OK:
		push_error("Could not save settings: %s" % error_string(err))
		return err
	_dirty = false
	return OK


## Saves if anything changed since the last save.
func flush() -> void:
	if _dirty:
		save_to_disk()


func _apply(key: StringName, value: Variant) -> void:
	if not apply_to_engine:
		return
	match key:
		LOCALE:
			TranslationServer.set_locale(resolve_locale(value as String))
		MAX_FPS:
			Engine.max_fps = value as int
		DARK_MODE:
			ThemeSwitch.apply(value as bool)


## Returns the locale to use for a LOCALE setting value ("" = device language, falling back
## to the first supported locale).
static func resolve_locale(setting_value: String) -> String:
	if setting_value != "":
		return setting_value
	var device := OS.get_locale_language()
	return device if device in SUPPORTED_LOCALES else SUPPORTED_LOCALES[0]


static func _coerce(default_value: Variant, value: Variant) -> Variant:
	var wanted := typeof(default_value)
	var actual := typeof(value)
	if actual == wanted:
		return value
	if wanted == TYPE_FLOAT and actual == TYPE_INT:
		return float(value as int)
	if wanted == TYPE_STRING_NAME and actual == TYPE_STRING:
		return StringName(value as String)
	return null


static func _section(key: StringName) -> String:
	return String(key).get_slice("/", 0)


static func _name_in_section(key: StringName) -> String:
	var s := String(key)
	return s.substr(s.find("/") + 1)
