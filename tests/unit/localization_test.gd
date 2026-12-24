extends GdUnitTestSuite
## Every UI text key exists in localization/strings.csv, with a text for every language.

const CSV_PATH := "res://localization/strings.csv"
const SCAN_DIRS: PackedStringArray = ["res://ui", "res://game", "res://core"]
## A translation key: UPPER_SNAKE_CASE with at least one underscore, inside quotes.
const KEY_PATTERN := '"([A-Z][A-Z0-9]*_[A-Z0-9_]+)"'


func test_every_row_is_complete() -> void:
	var rows := _read_csv()
	var header: PackedStringArray = rows[0]
	for row: PackedStringArray in rows.slice(1):
		assert_int(row.size()).override_failure_message("Bad row: %s" % [row]).is_equal(
			header.size()
		)
		for i in range(1, row.size()):
			(
				assert_str(row[i].strip_edges())
				. override_failure_message("%s has no %s text" % [row[0], header[i]])
				. is_not_empty()
			)


func test_languages_match_supported_locales() -> void:
	var header: PackedStringArray = _read_csv()[0]
	var languages := header.slice(1)
	languages.sort()
	var supported := SettingsService.SUPPORTED_LOCALES.duplicate()
	supported.sort()
	assert_array(Array(languages)).is_equal(Array(supported))


func test_translations_are_registered() -> void:
	var registered: PackedStringArray = ProjectSettings.get_setting(
		"internationalization/locale/translations"
	)
	for locale in SettingsService.SUPPORTED_LOCALES:
		assert_bool(registered.has("res://localization/strings.%s.translation" % locale)).is_true()


func test_keys_used_in_ui_exist() -> void:
	var keys := {}
	for row: PackedStringArray in _read_csv().slice(1):
		keys[row[0]] = true
	var regex := RegEx.create_from_string(KEY_PATTERN)
	var missing := PackedStringArray()
	for path in _project_files():
		var text := FileAccess.get_file_as_string(path)
		for match_result in regex.search_all(text):
			var key := match_result.get_string(1)
			if not keys.has(key):
				missing.append("%s in %s" % [key, path])
	assert_array(Array(missing)).is_empty()


func _read_csv() -> Array[PackedStringArray]:
	var rows: Array[PackedStringArray] = []
	var file := FileAccess.open(CSV_PATH, FileAccess.READ)
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() > 1 or (row.size() == 1 and not row[0].is_empty()):
			rows.append(row)
	return rows


func _project_files() -> PackedStringArray:
	var files := PackedStringArray()
	var pending := Array(SCAN_DIRS)
	while not pending.is_empty():
		var dir: String = pending.pop_back()
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for sub in DirAccess.get_directories_at(dir):
			pending.append(dir.path_join(sub))
		for file in DirAccess.get_files_at(dir):
			if file.get_extension() in ["tscn", "gd", "tres"]:
				files.append(dir.path_join(file))
	return files
