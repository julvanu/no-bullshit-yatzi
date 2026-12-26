extends GdUnitTestSuite


func test_safe_rect_is_full_viewport_when_unknown() -> void:
	var visible := Rect2(0, 0, 1080, 1920)
	var rect := PlatformService.compute_safe_rect(Rect2i(), Vector2i(1080, 1920), visible)
	assert_that(rect).is_equal(visible)


func test_safe_rect_maps_screen_pixels_to_viewport() -> void:
	# Window 540x1200 px shows a 1080x2400 viewport; a 50 px notch at the top.
	var safe_area := Rect2i(0, 50, 540, 1150)
	var rect := PlatformService.compute_safe_rect(
		safe_area, Vector2i(540, 1200), Rect2(0, 0, 1080, 2400)
	)
	assert_that(rect).is_equal(Rect2(0, 100, 1080, 2300))


func test_safe_rect_ignores_an_area_that_loses_a_large_part_of_the_screen() -> void:
	var visible := Rect2(0, 0, 1080, 2400)
	var window := Vector2i(540, 1200)
	# No bar or notch is that large: the height is wrong, the width still counts.
	var rect := PlatformService.compute_safe_rect(Rect2i(20, 0, 520, 600), window, visible)
	assert_that(rect).is_equal(Rect2(40, 0, 1040, 2400))
	# Lies completely outside of the window.
	rect = PlatformService.compute_safe_rect(Rect2i(0, 1300, 540, 1200), window, visible)
	assert_that(rect).is_equal(visible)


func test_keyboard_top_is_viewport_bottom_without_keyboard() -> void:
	var visible := Rect2(0, 0, 1080, 1920)
	var top := PlatformService.compute_keyboard_top(0, Vector2i(1080, 1920), visible)
	assert_float(top).is_equal(1920.0)


func test_keyboard_top_maps_screen_pixels_to_viewport() -> void:
	# Window 540x1200 px shows a 1080x2400 viewport; the keyboard is 500 px high.
	var top := PlatformService.compute_keyboard_top(
		500, Vector2i(540, 1200), Rect2(0, 0, 1080, 2400)
	)
	assert_float(top).is_equal(1400.0)


func test_lifecycle_notifications_reach_event_bus() -> void:
	var bus: EventBusService = auto_free(EventBusService.new())
	var platform: PlatformService = auto_free(PlatformService.new())
	platform.event_bus = bus
	var events: Array[String] = []
	bus.app_paused.connect(func() -> void: events.append("paused"))
	bus.app_resumed.connect(func() -> void: events.append("resumed"))
	bus.back_requested.connect(func() -> void: events.append("back"))
	platform.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	platform.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	platform.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_array(events).is_equal(["paused", "resumed", "back"])


func test_vibrate_is_safe_on_desktop() -> void:
	var platform: PlatformService = auto_free(PlatformService.new())
	platform.vibrate()
	assert_bool(platform.is_mobile()).is_false()


func test_apk_install_is_unavailable_on_desktop() -> void:
	var platform: PlatformService = auto_free(PlatformService.new())
	assert_bool(platform.can_install_apk()).is_false()
	assert_int(platform.install_apk("user://updates/x.apk")).is_equal(ERR_UNAVAILABLE)
