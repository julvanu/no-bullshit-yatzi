extends GdUnitTestSuite
## In the menus (the settings screen and the pause menu, on a phone-sized screen), a finger tap
## on a dropdown opens its choices and a second tap on a choice selects it: the setting changes
## and the dropdown shows it. Taps go through the viewport the way Android delivers them (a
## touch whose finger moves a little, plus the mouse click Android emulates from it), not
## through signals.

const SettingsScreenScene := preload("res://ui/screens/settings/settings_screen.tscn")
const PauseOverlayScene := preload("res://ui/components/pause_overlay/pause_overlay.tscn")
## How far the finger moves during a tap (viewport pixels; below the scroll deadzone).
const FINGER_SLIP := Vector2(3, 9)
const PHONE := Vector2i(1080, 1920)

var _settings: SettingsService


func before_test() -> void:
	var dir := create_temp_dir("settings_dropdown/%d" % Time.get_ticks_usec())
	_settings = auto_free(SettingsService.new())
	_settings.file_path = dir.path_join("settings.cfg")
	_settings.apply_to_engine = false
	add_child(_settings)


func after_test() -> void:
	get_tree().paused = false


## The settings screen alone in its own viewport (a phone screen), so touches reach only it.
func _screen() -> Control:
	var phone := SubViewport.new()
	phone.size = PHONE
	add_child(phone)
	auto_free(phone)
	var screen := SettingsScreenScene.instantiate() as Control
	(screen.find_child("SettingsPanel", true, false) as SettingsPanel).settings = _settings
	phone.add_child(screen)
	await _frames(3)
	return screen


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


## A short finger tap at [param position] (screen pixels), as Android delivers it: touch down,
## the finger slipping a little, touch up; each touch followed by its emulated mouse event.
func _tap(on: Node, position: Vector2) -> void:
	var viewport := on.get_viewport()
	viewport.push_input(_touch(position, true), true)
	viewport.push_input(_emulated_click(position, true), true)
	await _frames(1)
	for i in 3:
		var drag := InputEventScreenDrag.new()
		drag.relative = FINGER_SLIP / 3.0
		drag.position = position + FINGER_SLIP * (i + 1) / 3.0
		viewport.push_input(drag, true)
		await _frames(1)
	viewport.push_input(_touch(position + FINGER_SLIP, false), true)
	viewport.push_input(_emulated_click(position + FINGER_SLIP, false), true)
	await _frames(3)


func _touch(position: Vector2, pressed: bool) -> InputEventScreenTouch:
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.position = position
	touch.pressed = pressed
	return touch


func _emulated_click(position: Vector2, pressed: bool) -> InputEventMouseButton:
	var click := InputEventMouseButton.new()
	click.device = InputEvent.DEVICE_ID_EMULATION
	click.button_index = MOUSE_BUTTON_LEFT
	click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	click.position = position
	click.global_position = position
	click.pressed = pressed
	return click


## Scrolls the settings list so that [param control] is fully on screen.
func _bring_into_view(screen: Node, control: Control) -> void:
	var scroll := screen.find_child("Scroll", true, false) as ScrollContainer
	scroll.ensure_control_visible(control)
	await _frames(3)


## Taps dropdown [param row_name] open and then its choice [param index] on the settings
## screen; returns the row.
func _pick(row_name: String, index: int) -> SettingOption:
	var screen: Control = await _screen()
	return await _pick_in(screen, row_name, index)


func _pick_in(screen: Node, row_name: String, index: int) -> SettingOption:
	var row := screen.find_child(row_name, true, false) as SettingOption
	assert_bool(row.is_visible_in_tree()).override_failure_message("row hidden").is_true()
	await _bring_into_view(screen, row.button)
	await _tap(screen, row.button.get_global_rect().get_center())
	assert_bool(row.is_open()).override_failure_message("a tap did not open the list").is_true()
	var choice := row.choice_buttons()[index]
	await _bring_into_view(screen, choice)
	assert_bool(choice.is_visible_in_tree()).override_failure_message("choice hidden").is_true()
	await _tap(screen, choice.get_global_rect().get_center())
	return row


func test_a_tap_selects_a_language() -> void:
	var row: SettingOption = await _pick("Language", 2)
	assert_str(str(_settings.get_value(SettingsService.LOCALE))).is_equal("de")
	assert_int(row.selected).is_equal(2)


func test_a_tap_selects_a_frame_rate_limit() -> void:
	var row: SettingOption = await _pick("FpsLimit", 0)
	assert_int(_settings.get_value(SettingsService.MAX_FPS) as int).is_equal(30)
	assert_str(row.button.text).is_equal("30")


func test_a_tap_selects_a_choice_in_the_pause_menu() -> void:
	var phone := SubViewport.new()
	phone.size = PHONE
	add_child(phone)
	auto_free(phone)
	var overlay := PauseOverlayScene.instantiate() as PauseOverlay
	(overlay.find_child("SettingsPanel", true, false) as SettingsPanel).settings = _settings
	phone.add_child(overlay)
	overlay.open()
	# The game host pauses the tree while its pause menu is open.
	get_tree().paused = true
	await _frames(3)
	var settings_button := overlay.find_child("SettingsButton", true, false) as Button
	await _tap(settings_button, settings_button.get_global_rect().get_center())
	var row: SettingOption = await _pick_in(overlay, "FpsLimit", 2)
	assert_int(_settings.get_value(SettingsService.MAX_FPS) as int).is_equal(120)
	assert_int(row.selected).is_equal(2)
