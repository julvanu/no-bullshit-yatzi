extends GdUnitTestSuite
## In-game guides (ADR 0003): shown the first time, not again, skipping counts as seen, "Show
## guides again" resets them, and a guide pauses what it covers.

const SettingsPanelScene := preload("res://ui/components/settings/settings_panel.tscn")
const TOKENS_PATH := "res://ui/theme/design_tokens.tres"

var _settings: SettingsService


func before_test() -> void:
	var dir := create_temp_dir("guide/%d" % Time.get_ticks_usec())
	_settings = auto_free(SettingsService.new())
	_settings.file_path = dir.path_join("settings.cfg")
	_settings.apply_to_engine = false
	add_child(_settings)


func _overlay() -> GuideOverlay:
	var overlay: GuideOverlay = auto_free(GuideOverlay.new())
	overlay.book.settings = _settings
	add_child(overlay)
	return overlay


func _steps(count: int) -> Array[GuideStep]:
	var steps: Array[GuideStep] = []
	for i in count:
		steps.append(GuideStep.make("GUIDE_NEXT", Rect2(100, 100 + i * 50, 80, 40)))
	return steps


func test_book_remembers_seen_guides_in_the_settings() -> void:
	var book := GuideBook.new()
	book.settings = _settings
	assert_bool(book.is_seen(&"basics")).is_false()
	book.mark_seen(&"basics")
	assert_bool(book.is_seen(&"basics")).is_true()
	assert_array(Array(_settings.get_value(GuideBook.SETTING) as PackedStringArray)).contains(
		["basics"]
	)
	# Another book on the same settings (a restart) knows it too.
	var again := GuideBook.new()
	again.settings = _settings
	assert_bool(again.is_seen(&"basics")).is_true()
	again.reset()
	assert_bool(book.is_seen(&"basics")).is_false()


func test_book_without_settings_remembers_in_memory() -> void:
	var book := GuideBook.new()
	book.mark_seen(&"map")
	assert_bool(book.is_seen(&"map")).is_true()
	assert_bool(book.is_seen(&"hangar")).is_false()
	book.reset()
	assert_bool(book.is_seen(&"map")).is_false()


func test_a_guide_shows_the_first_time_only() -> void:
	var overlay := _overlay()
	assert_bool(overlay.offer(&"map", _steps(3))).is_true()
	assert_bool(overlay.visible).is_true()
	assert_str(String(overlay.current_id())).is_equal("map")
	overlay.next()
	overlay.next()
	assert_int(overlay.current_step()).is_equal(2)
	overlay.next()
	assert_bool(overlay.is_showing()).is_false()
	assert_bool(overlay.visible).is_false()
	assert_bool(overlay.offer(&"map", _steps(3))).is_false()
	assert_bool(overlay.is_showing()).is_false()


func test_skip_ends_the_guide_and_counts_as_seen() -> void:
	var overlay := _overlay()
	var closed: Array = []
	overlay.guide_closed.connect(
		func(id: StringName, skipped: bool) -> void: closed.append([id, skipped])
	)
	overlay.offer(&"hangar", _steps(2))
	overlay.skip()
	assert_bool(overlay.is_showing()).is_false()
	assert_array(closed).is_equal([[&"hangar", true]])
	assert_bool(overlay.book.is_seen(&"hangar")).is_true()
	assert_bool(overlay.offer(&"hangar", _steps(2))).is_false()


func test_show_guides_again_resets_them() -> void:
	var overlay := _overlay()
	overlay.offer(&"boss", _steps(1))
	overlay.next()
	assert_bool(overlay.offer(&"boss", _steps(1))).is_false()
	var button: SettingResetButton = auto_free(SettingResetButton.new())
	button.key = GuideBook.SETTING
	button.text = "SETTINGS_SHOW_GUIDES"
	button.done_text = "SETTINGS_GUIDES_RESET"
	button.settings = _settings
	add_child(button)
	assert_bool(button.visible).is_true()
	assert_bool(button.disabled).is_false()
	button.pressed.emit()
	assert_bool(button.disabled).is_true()
	assert_str(button.text).is_equal("SETTINGS_GUIDES_RESET")
	assert_bool(overlay.offer(&"boss", _steps(1))).is_true()


func test_the_settings_panel_resets_the_guides_setting() -> void:
	var panel: SettingsPanel = SettingsPanelScene.instantiate()
	panel.settings = _settings
	auto_free(panel)
	add_child(panel)
	var button := panel.find_child("ShowGuides") as SettingResetButton
	assert_str(String(button.key)).is_equal(String(GuideBook.SETTING))
	assert_bool(button.visible).is_true()
	assert_bool(button.disabled).is_true()


func test_reset_button_hides_without_its_setting() -> void:
	var button: SettingResetButton = auto_free(SettingResetButton.new())
	button.key = &"game/not_registered"
	button.settings = _settings
	add_child(button)
	assert_bool(button.visible).is_false()


func test_guides_wait_for_each_other_and_pause_what_they_cover() -> void:
	var overlay := _overlay()
	var battle: Node = auto_free(Node.new())
	add_child(battle)
	overlay.offer(&"basics", _steps(1), battle)
	assert_int(battle.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_bool(overlay.offer(&"items", _steps(1), battle)).is_true()
	assert_bool(overlay.offer(&"items", _steps(1), battle)).is_false()
	assert_str(String(overlay.current_id())).is_equal("basics")
	overlay.next()
	assert_str(String(overlay.current_id())).is_equal("items")
	assert_int(battle.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	overlay.next()
	assert_int(battle.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)


func test_a_guide_for_a_closed_level_is_dropped_unseen() -> void:
	var overlay := _overlay()
	var battle := Node.new()
	add_child(battle)
	overlay.offer(&"secondary", _steps(2), battle)
	battle.free()
	await await_idle_frame()
	assert_bool(overlay.is_showing()).is_false()
	assert_bool(overlay.book.is_seen(&"secondary")).is_false()


func test_a_waiting_guide_for_a_closed_level_is_dropped() -> void:
	var overlay := _overlay()
	var battle := Node.new()
	add_child(battle)
	overlay.offer(&"map", _steps(1))
	overlay.offer(&"boss", _steps(1), battle)
	battle.free()
	overlay.next()
	assert_bool(overlay.is_showing()).is_false()
	assert_bool(overlay.book.is_seen(&"boss")).is_false()


func test_a_guide_offered_when_another_closes_is_shown() -> void:
	var overlay := _overlay()
	overlay.guide_closed.connect(
		func(id: StringName, _skipped: bool) -> void:
			if id == &"first":
				overlay.offer(&"second", _steps(1))
	)
	overlay.offer(&"first", _steps(1))
	overlay.next()
	assert_str(String(overlay.current_id())).is_equal("second")
	assert_bool(overlay.visible).is_true()


func test_a_disabled_overlay_shows_nothing() -> void:
	var overlay := _overlay()
	overlay.enabled = false
	assert_bool(overlay.offer(&"map", _steps(1))).is_false()
	assert_bool(overlay.is_showing()).is_false()


func test_an_idle_overlay_does_no_work() -> void:
	var overlay := _overlay()
	assert_bool(overlay.is_processing()).is_false()
	overlay.offer(&"map", _steps(1))
	assert_bool(overlay.is_processing()).is_true()
	overlay.next()
	assert_bool(overlay.is_processing()).is_false()


func test_every_step_has_a_skip_button_big_enough_to_touch() -> void:
	var overlay := _overlay()
	overlay.offer(&"map", _steps(3))
	var target := (load(TOKENS_PATH) as DesignTokens).touch_target
	for i in 3:
		assert_int(overlay.current_step()).is_equal(i)
		var skip := overlay.find_child("Skip", true, false) as Button
		assert_bool(skip.is_visible_in_tree()).is_true()
		assert_float(skip.get_combined_minimum_size().y).is_greater_equal(target)
		overlay.next()


func test_keyboard_and_gamepad_focus_goes_to_the_guide_and_back() -> void:
	var play: Button = auto_free(Button.new())
	add_child(play)
	play.grab_focus()
	var overlay := _overlay()
	overlay.offer(&"map", _steps(1))
	var next := overlay.find_child("Next", true, false) as Button
	assert_bool(next.has_focus()).is_true()
	next.pressed.emit()
	assert_bool(overlay.is_showing()).is_false()
	assert_bool(play.has_focus()).is_true()


func test_the_card_stays_on_screen_and_off_its_target() -> void:
	var overlay := _overlay()
	var card := overlay.find_child("Card", true, false) as Control
	var screen := overlay.get_viewport_rect()
	var id := 0
	for at: Vector2 in [Vector2(0, 20), Vector2(900, 900), Vector2(500, screen.size.y - 200)]:
		var target := Rect2(at, Vector2(120, 80))
		var steps: Array[GuideStep] = [GuideStep.make("GUIDE_NEXT", target)]
		overlay.offer(StringName("at_%d" % id), steps)
		assert_bool(screen.encloses(card.get_global_rect())).is_true()
		assert_bool(card.get_global_rect().intersects(target)).is_false()
		overlay.next()
		id += 1


func test_a_step_points_at_a_control_a_rectangle_or_a_moving_thing() -> void:
	var control: Control = auto_free(Control.new())
	control.position = Vector2(30, 40)
	control.size = Vector2(50, 60)
	add_child(control)
	assert_that(GuideStep.make("GUIDE_NEXT", control).target_rect()).is_equal(Rect2(30, 40, 50, 60))
	control.visible = false
	assert_that(GuideStep.make("GUIDE_NEXT", control).target_rect()).is_equal(Rect2())
	assert_that(GuideStep.make("GUIDE_NEXT", Rect2(1, 2, 3, 4)).target_rect()).is_equal(
		Rect2(1, 2, 3, 4)
	)
	var x := [0.0]
	var moving := GuideStep.make(
		"GUIDE_NEXT", func() -> Rect2: return Rect2(x[0] as float, 0, 10, 10)
	)
	x[0] = 70.0
	assert_that(moving.target_rect()).is_equal(Rect2(70, 0, 10, 10))
	assert_that(GuideStep.make("GUIDE_NEXT").target_rect()).is_equal(Rect2())
