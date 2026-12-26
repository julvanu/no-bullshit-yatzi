extends GdUnitTestSuite
## ScreenBase back handling, SafeAreaContainer insets and keyboard avoidance.

const SettingsScreenScene := preload("res://ui/screens/settings/settings_screen.tscn")
const PauseOverlayScene := preload("res://ui/components/pause_overlay/pause_overlay.tscn")


class CountingScreen:
	extends ScreenBase
	var backs := 0

	func on_back() -> void:
		backs += 1


func test_back_runs_once_per_frame() -> void:
	var screen: CountingScreen = auto_free(CountingScreen.new())
	screen.animate_in = false
	add_child(screen)
	screen.request_back()
	screen.request_back()
	assert_int(screen.backs).is_equal(1)
	await get_tree().process_frame
	screen.request_back()
	assert_int(screen.backs).is_equal(2)


func test_back_ignored_while_hidden() -> void:
	var screen: CountingScreen = auto_free(CountingScreen.new())
	screen.animate_in = false
	add_child(screen)
	screen.visible = false
	screen.request_back()
	assert_int(screen.backs).is_equal(0)


func test_back_follows_event_bus() -> void:
	var bus: EventBusService = auto_free(EventBusService.new())
	var screen: CountingScreen = auto_free(CountingScreen.new())
	screen.animate_in = false
	screen.event_bus = bus
	add_child(screen)
	bus.back_requested.emit()
	assert_int(screen.backs).is_equal(1)


func test_safe_area_adds_insets_to_margin() -> void:
	var container: SafeAreaContainer = auto_free(SafeAreaContainer.new())
	container.margin = 10
	add_child(container)
	var visible_rect := Rect2(0, 0, 1080, 1920)
	container.apply_insets(visible_rect, Rect2(0, 100, 1080, 1760))
	assert_int(container.get_theme_constant(&"margin_top")).is_equal(110)
	assert_int(container.get_theme_constant(&"margin_bottom")).is_equal(70)
	assert_int(container.get_theme_constant(&"margin_left")).is_equal(10)


func test_keyboard_pan_lifts_a_covered_field_above_the_keyboard() -> void:
	var covered := Rect2(100, 1500, 600, 120)
	var pan := SafeAreaContainer.keyboard_pan(covered, 1100.0, 1920.0)
	assert_float(pan).is_equal(1500.0 + 120.0 + SafeAreaContainer.KEYBOARD_GAP - 1100.0)
	# A field above the keyboard stays where it is.
	var above := Rect2(100, 300, 600, 120)
	assert_float(SafeAreaContainer.keyboard_pan(above, 1100.0, 1920.0)).is_zero()
	# Never moves further than the keyboard is high.
	var at_bottom := Rect2(100, 1880, 600, 120)
	assert_float(SafeAreaContainer.keyboard_pan(at_bottom, 1500.0, 1920.0)).is_equal(420.0)


func _settings_service() -> SettingsService:
	var dir := create_temp_dir("keyboard/%d" % Time.get_ticks_usec())
	var settings: SettingsService = auto_free(SettingsService.new())
	settings.file_path = dir.path_join("settings.cfg")
	settings.apply_to_engine = false
	settings.admin_password_sha256 = "open sesame".sha256_text()
	add_child(settings)
	return settings


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


## True when [param control] is fully inside the visible part of [param scroll].
func _shown_in(control: Control, scroll: ScrollContainer) -> bool:
	return scroll.get_global_rect().grow(1.0).encloses(control.get_global_rect())


## Asks for the admin password in [param section], opens a phone-sized keyboard over the lower
## 42 % of the screen and checks that the password field stays in sight, then closes it.
func _check_password_field_above_keyboard(
	safe_area: SafeAreaContainer, scroll: ScrollContainer, section: AdminModeSection
) -> void:
	section.toggle.button_pressed = true
	await _frames(3)
	var field := section.password_edit
	assert_bool(field.has_focus()).is_true()
	# The field that asks for the password is scrolled into sight.
	assert_bool(_shown_in(field, scroll)).is_true()
	var margin_bottom := safe_area.get_theme_constant(&"margin_bottom")
	var bottom := safe_area.get_viewport().get_visible_rect().end.y
	var keyboard_top := roundf(bottom * 0.58)
	safe_area.avoid_keyboard(keyboard_top, bottom, false)
	await _frames(6)
	var rect := field.get_global_rect()
	assert_float(rect.end.y).is_less_equal(keyboard_top)
	assert_float(rect.position.y).is_greater_equal(0.0)
	assert_bool(_shown_in(field, scroll)).is_true()
	# The keyboard closes: everything goes back.
	safe_area.avoid_keyboard(bottom, bottom, false)
	await _frames(3)
	assert_float(safe_area.keyboard_offset).is_zero()
	assert_int(safe_area.get_theme_constant(&"margin_bottom")).is_equal(margin_bottom)


func test_keyboard_does_not_hide_the_admin_password_field() -> void:
	var settings := _settings_service()
	var screen: SettingsScreen = SettingsScreenScene.instantiate()
	screen.animate_in = false
	auto_free(screen)
	var scroll := screen.get_node(^"SafeArea/MaxWidth/Layout/Scroll") as ScrollContainer
	var panel := scroll.get_node(^"SettingsPanel") as SettingsPanel
	panel.settings = settings
	add_child(screen)
	var safe_area := screen.get_node(^"SafeArea") as SafeAreaContainer
	var section := panel.get_node(^"%AdminSection") as AdminModeSection
	await _check_password_field_above_keyboard(safe_area, scroll, section)
	# The settings screen shrinks above the keyboard instead of moving: its title stays.
	var title := screen.get_node(^"SafeArea/MaxWidth/Layout/Title") as Control
	var bottom := screen.get_viewport().get_visible_rect().end.y
	safe_area.avoid_keyboard(roundf(bottom * 0.58), bottom, false)
	await _frames(6)
	assert_float(title.get_global_rect().position.y).is_greater_equal(0.0)


func test_keyboard_does_not_hide_the_password_field_in_the_pause_menu() -> void:
	var settings := _settings_service()
	var overlay: PauseOverlay = PauseOverlayScene.instantiate()
	auto_free(overlay)
	var scroll := overlay.get_node(^"%Scroll") as ScrollContainer
	var panel := scroll.get_node(^"SettingsPanel") as SettingsPanel
	panel.settings = settings
	add_child(overlay)
	overlay.open()
	(overlay.get_node(^"%SettingsButton") as Button).pressed.emit()
	var safe_area := overlay.get_node(^"SafeArea") as SafeAreaContainer
	var section := panel.get_node(^"%AdminSection") as AdminModeSection
	await _check_password_field_above_keyboard(safe_area, scroll, section)


func test_unwrap_joins_hard_wrapped_lines() -> void:
	var text := "one\ntwo\n\nthree\nfour\n"
	assert_str(CreditsScreen.unwrap(text)).is_equal("one two\n\nthree four")


func test_third_party_summary_lists_components() -> void:
	assert_str(CreditsScreen.third_party_summary()).contains("FreeType")


func test_safe_area_follows_bars_that_appear_without_a_resize() -> void:
	var container: SafeAreaContainer = auto_free(SafeAreaContainer.new())
	container.margin = 0
	add_child(container)
	var height := container.get_viewport().get_visible_rect().size.y
	container.follow_safe_area(Rect2i(0, 0, 100, 200), Vector2i(100, 200))
	assert_int(container.get_theme_constant(&"margin_bottom")).is_equal(0)
	container.follow_safe_area(Rect2i(0, 0, 100, 180), Vector2i(100, 200))
	assert_int(container.get_theme_constant(&"margin_bottom")).is_equal(ceili(height * 0.1))


func test_only_a_focused_text_field_makes_room_for_the_keyboard() -> void:
	var container: SafeAreaContainer = auto_free(SafeAreaContainer.new())
	container.margin = 0
	add_child(container)
	var button := Button.new()
	var field := LineEdit.new()
	for control: Control in [button, field]:
		container.add_child(control)
	var window := Vector2i(100, 200)
	var height := container.get_viewport().get_visible_rect().size.y
	container.follow_keyboard(80, window)
	assert_int(container.get_theme_constant(&"margin_bottom")).is_equal(0)
	button.grab_focus()
	container.follow_keyboard(80, window)
	assert_int(container.get_theme_constant(&"margin_bottom")).is_equal(0)
	field.grab_focus()
	container.follow_keyboard(80, window)
	assert_int(container.get_theme_constant(&"margin_bottom")).is_equal(ceili(height * 0.4))
	# The field is left, but Godot still reports the old height.
	field.release_focus()
	container.follow_keyboard(80, window)
	assert_int(container.get_theme_constant(&"margin_bottom")).is_equal(0)
