class_name SaveGameService
extends Node
## Versioned save games: one JSON file per slot in [member save_dir], with schema migrations,
## atomic writes and an automatic backup. Use the `SaveGame` autoload:
## [codeblock]
## SaveGame.save_slot("main", {"level": 3, "stars": [1, 2], "player_pos": Vector2(4, 2)})
## var data := SaveGame.load_slot("main")   # {} if the slot doesn't exist or can't be read
## [/codeblock]
## Data is a Dictionary of plain Godot values (bool, int, float, String, Vector2, Color, arrays,
## nested dictionaries, ...). Types survive the round trip. Objects and Resources are rejected.
##
## When the layout of the saved data changes, bump [member schema_version] and register a
## migration for the previous version:
## [codeblock]
## SaveGame.schema_version = 2
## SaveGame.register_migration(1, func(data: Dictionary) -> Dictionary:
##     data["coins"] = 0
##     return data)
## [/codeblock]

const FILE_EXTENSION := ".json"
const BACKUP_SUFFIX := ".bak"
const TMP_SUFFIX := ".tmp"

## Version of the data layout written by this build.
var schema_version := 1
var save_dir := "user://saves"
## Error of the last save/load call (OK on success, ERR_FILE_NOT_FOUND for a missing slot).
var last_error := OK

var _migrations: Dictionary[int, Callable] = {}


## Registers [param migration] ([code]func(data: Dictionary) -> Dictionary[/code]) that upgrades
## data from [param from_version] to [code]from_version + 1[/code].
func register_migration(from_version: int, migration: Callable) -> void:
	_migrations[from_version] = migration


## Writes [param data] to [param slot]. The previous file is kept as a backup.
func save_slot(slot: String, data: Dictionary) -> Error:
	last_error = _save(slot, data)
	if last_error != OK:
		push_error("Saving slot '%s' failed: %s" % [slot, error_string(last_error)])
	return last_error


## Reads [param slot] and migrates it to [member schema_version]. Falls back to the backup if
## the main file is damaged. Returns {} on failure; see [member last_error].
func load_slot(slot: String) -> Dictionary:
	if not is_valid_slot_name(slot):
		last_error = ERR_INVALID_PARAMETER
		return {}
	var path := slot_path(slot)
	var result := _load_file(path)
	if last_error != OK and FileAccess.file_exists(path + BACKUP_SUFFIX):
		var main_error := last_error
		result = _load_file(path + BACKUP_SUFFIX)
		if last_error == OK and main_error != ERR_FILE_NOT_FOUND:
			push_warning("Save slot '%s' was damaged; loaded the backup." % slot)
	if last_error != OK and last_error != ERR_FILE_NOT_FOUND:
		push_error("Loading slot '%s' failed: %s" % [slot, error_string(last_error)])
	return result


func has_slot(slot: String) -> bool:
	if not is_valid_slot_name(slot):
		return false
	var path := slot_path(slot)
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + BACKUP_SUFFIX)


## Deletes the slot and its backup.
func delete_slot(slot: String) -> Error:
	if not is_valid_slot_name(slot):
		return ERR_INVALID_PARAMETER
	var path := slot_path(slot)
	for file: String in [path, path + BACKUP_SUFFIX, path + TMP_SUFFIX]:
		if FileAccess.file_exists(file):
			var err := DirAccess.remove_absolute(file)
			if err != OK:
				return err
	return OK


## Names of all existing slots, sorted.
func list_slots() -> PackedStringArray:
	var slots: PackedStringArray = []
	for file in DirAccess.get_files_at(save_dir):
		if file.ends_with(FILE_EXTENSION):
			slots.append(file.trim_suffix(FILE_EXTENSION))
		elif file.ends_with(FILE_EXTENSION + BACKUP_SUFFIX):
			var slot := file.trim_suffix(FILE_EXTENSION + BACKUP_SUFFIX)
			if slot not in slots:
				slots.append(slot)
	slots.sort()
	return slots


func slot_path(slot: String) -> String:
	return save_dir.path_join(slot + FILE_EXTENSION)


## Slot names are used as file names: letters, digits, "_" and "-" only.
static func is_valid_slot_name(slot: String) -> bool:
	if slot.is_empty() or slot.length() > 64:
		return false
	var regex := RegEx.create_from_string("^[A-Za-z0-9_-]+$")
	return regex.search(slot) != null


func _save(slot: String, data: Dictionary) -> Error:
	if not is_valid_slot_name(slot):
		return ERR_INVALID_PARAMETER
	if _contains_object(data):
		return ERR_INVALID_DATA
	var err := DirAccess.make_dir_recursive_absolute(save_dir)
	if err != OK:
		return err
	var envelope := {
		"schema_version": schema_version,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"data": JSON.from_native(data),
	}
	var path := slot_path(slot)
	var tmp_path := path + TMP_SUFFIX
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(envelope, "\t"))
	file.close()
	if FileAccess.file_exists(path):
		err = DirAccess.rename_absolute(path, path + BACKUP_SUFFIX)
		if err != OK:
			return err
	return DirAccess.rename_absolute(tmp_path, path)


func _load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		last_error = ERR_FILE_NOT_FOUND
		return {}
	var envelope: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not envelope is Dictionary:
		last_error = ERR_PARSE_ERROR
		return {}
	var env := envelope as Dictionary
	var version_value: Variant = env.get("schema_version")
	var native: Variant = JSON.to_native(env.get("data"))
	if not (version_value is float or version_value is int) or not native is Dictionary:
		last_error = ERR_FILE_CORRUPT
		return {}
	return _migrate(native as Dictionary, int(version_value as float))


func _migrate(data: Dictionary, version: int) -> Dictionary:
	if version > schema_version:
		last_error = ERR_FILE_UNRECOGNIZED  # written by a newer build
		return {}
	var migrated := data
	while version < schema_version:
		if not _migrations.has(version):
			last_error = ERR_UNAVAILABLE
			push_error("No save migration registered for version %d" % version)
			return {}
		migrated = _migrations[version].call(migrated)
		version += 1
	last_error = OK
	return migrated


static func _contains_object(value: Variant) -> bool:
	match typeof(value):
		TYPE_OBJECT:
			return true
		TYPE_DICTIONARY:
			var dict := value as Dictionary
			for key: Variant in dict:
				if _contains_object(key) or _contains_object(dict[key]):
					return true
		TYPE_ARRAY:
			for item: Variant in value as Array:
				if _contains_object(item):
					return true
	return false
