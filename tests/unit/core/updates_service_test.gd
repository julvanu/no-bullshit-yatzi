extends GdUnitTestSuite
## UpdatesService: looks for a new build by itself and fetches it, unless the player said no.

var _settings: SettingsService
var _event_bus: EventBusService
var _updater: FakeUpdater
var _updates: UpdatesService


func before_test() -> void:
	var dir := create_temp_dir("updates/%d" % Time.get_ticks_usec())
	_settings = auto_free(SettingsService.new())
	_settings.file_path = dir.path_join("settings.cfg")
	_settings.apply_to_engine = false
	add_child(_settings)
	_event_bus = auto_free(EventBusService.new())
	_updater = FakeUpdater.create(dir, auto_free(FakePlatform.new()) as FakePlatform)
	_updates = auto_free(UpdatesService.new())
	_updates.settings = _settings
	_updates.event_bus = _event_bus
	_updates.updater = _updater


func test_looks_for_a_new_build_at_the_start_and_downloads_it() -> void:
	add_child(_updates)
	assert_int(_updater.checks).is_equal(1)
	_updater.publish(2)
	assert_int(_updater.downloads).is_equal(1)
	assert_bool(_updates.is_ready_to_install()).is_false()
	await _updater.finish_download()
	assert_bool(_updates.is_ready_to_install()).is_true()


func test_downloads_nothing_when_up_to_date() -> void:
	add_child(_updates)
	_updater.publish(1)
	assert_int(_updater.downloads).is_equal(0)


func test_looks_again_when_the_app_comes_back_but_not_all_the_time() -> void:
	add_child(_updates)
	_updater.publish(1)
	_event_bus.app_resumed.emit()
	assert_int(_updater.checks).is_equal(1)
	_updates.min_interval_msec = 0
	_event_bus.app_resumed.emit()
	assert_int(_updater.checks).is_equal(2)


func test_does_nothing_when_switched_off() -> void:
	_settings.set_value(SettingsService.AUTOMATIC_UPDATES, false)
	add_child(_updates)
	_event_bus.app_resumed.emit()
	assert_int(_updater.checks).is_equal(0)
	# Looking by hand still works, and doesn't download by itself.
	_updater.publish(2)
	assert_int(_updater.downloads).is_equal(0)
	# Switching it on carries on right away.
	_settings.set_value(SettingsService.AUTOMATIC_UPDATES, true)
	assert_int(_updater.downloads).is_equal(1)


func test_does_nothing_in_builds_that_are_not_published() -> void:
	_updater.manifest_url = ""
	add_child(_updates)
	assert_int(_updater.checks).is_equal(0)


func test_an_update_waiting_for_the_player_is_not_replaced() -> void:
	add_child(_updates)
	_updater.publish(2)
	await _updater.finish_download()
	_updates.min_interval_msec = 0
	_event_bus.app_resumed.emit()
	assert_int(_updater.checks).is_equal(1)
