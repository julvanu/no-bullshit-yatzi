extends GdUnitTestSuite

var _save: SaveGameService


func before_test() -> void:
	_save = auto_free(SaveGameService.new())
	_save.save_dir = create_temp_dir("save_game_test/%d" % Time.get_ticks_usec())


func test_round_trip_keeps_godot_types() -> void:
	var data := {"level": 3, "ratio": 0.5, "pos": Vector2(4, 2), "tint": Color.RED, "stars": [1, 2]}
	assert_int(_save.save_slot("main", data)).is_equal(OK)
	var loaded := _save.load_slot("main")
	assert_int(_save.last_error).is_equal(OK)
	assert_dict(loaded).is_equal(data)
	assert_int(typeof(loaded["level"])).is_equal(TYPE_INT)
	assert_int(typeof(loaded["pos"])).is_equal(TYPE_VECTOR2)


func test_missing_slot_returns_empty_dictionary() -> void:
	assert_dict(_save.load_slot("nothing")).is_empty()
	assert_int(_save.last_error).is_equal(ERR_FILE_NOT_FOUND)
	assert_bool(_save.has_slot("nothing")).is_false()


func test_invalid_slot_names_are_rejected() -> void:
	assert_int(_save.save_slot("../evil", {})).is_equal(ERR_INVALID_PARAMETER)
	assert_int(_save.save_slot("", {})).is_equal(ERR_INVALID_PARAMETER)
	assert_bool(SaveGameService.is_valid_slot_name("slot_1-a")).is_true()


func test_objects_are_rejected() -> void:
	var node: Node = auto_free(Node.new())
	assert_int(_save.save_slot("main", {"node": node})).is_equal(ERR_INVALID_DATA)
	assert_bool(_save.has_slot("main")).is_false()


func test_damaged_file_falls_back_to_backup() -> void:
	_save.save_slot("main", {"version": "first"})
	_save.save_slot("main", {"version": "second"})
	var file := FileAccess.open(_save.slot_path("main"), FileAccess.WRITE)
	file.store_string("{ broken")
	file.close()
	assert_dict(_save.load_slot("main")).is_equal({"version": "first"})
	assert_int(_save.last_error).is_equal(OK)


func test_migrations_upgrade_old_data() -> void:
	_save.save_slot("main", {"level": 2})
	_save.schema_version = 3
	_save.register_migration(
		1,
		func(data: Dictionary) -> Dictionary:
			data["coins"] = 0
			return data
	)
	_save.register_migration(
		2,
		func(data: Dictionary) -> Dictionary:
			data["level"] = (data["level"] as int) + 10
			return data
	)
	assert_dict(_save.load_slot("main")).is_equal({"level": 12, "coins": 0})


func test_missing_migration_fails() -> void:
	_save.save_slot("main", {"level": 2})
	_save.schema_version = 2
	assert_dict(_save.load_slot("main")).is_empty()
	assert_int(_save.last_error).is_equal(ERR_UNAVAILABLE)


func test_data_from_newer_build_is_rejected() -> void:
	_save.schema_version = 5
	_save.save_slot("main", {"level": 2})
	_save.schema_version = 4
	assert_dict(_save.load_slot("main")).is_empty()
	assert_int(_save.last_error).is_equal(ERR_FILE_UNRECOGNIZED)


func test_list_and_delete_slots() -> void:
	_save.save_slot("b", {})
	_save.save_slot("a", {})
	_save.save_slot("a", {"again": true})
	assert_array(Array(_save.list_slots())).is_equal(["a", "b"])
	assert_int(_save.delete_slot("a")).is_equal(OK)
	assert_array(Array(_save.list_slots())).is_equal(["b"])
