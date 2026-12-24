extends GdUnitTestSuite
## Guide steps that ask the player to do something (ADR 0003): they can do it right where the step
## points, the guide goes on once it is done, and nothing else is possible meanwhile.

var _settings: SettingsService


func before_test() -> void:
	var dir := create_temp_dir("guide_task/%d" % Time.get_ticks_usec())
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


func _touch(at: Vector2, is_down: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = at
	touch.pressed = is_down
	get_viewport().push_input(touch, true)


func test_a_task_runs_what_the_guide_stops_until_it_is_done() -> void:
	var overlay := _overlay()
	var battle: Node = auto_free(Node.new())
	battle.add_user_signal("collected", [{"name": "what", "type": TYPE_STRING_NAME}])
	add_child(battle)
	var practice: Array[bool] = []
	var steps := _steps(3)
	steps[1].task(Signal(battle, &"collected"), func(is_on: bool) -> void: practice.append(is_on))
	overlay.offer(&"items", steps, battle)
	# Only while its own step is showing.
	battle.emit_signal(&"collected", &"shield")
	assert_int(overlay.current_step()).is_equal(0)
	assert_int(battle.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	overlay.next()
	assert_int(battle.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
	assert_array(practice).is_equal([true])
	battle.emit_signal(&"collected", &"shield")
	assert_int(overlay.current_step()).is_equal(2)
	assert_int(battle.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_array(practice).is_equal([true, false])
	battle.emit_signal(&"collected", &"shield")
	assert_int(overlay.current_step()).is_equal(2)
	overlay.next()
	assert_int(battle.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)


func test_skipping_or_closing_during_a_task_ends_it() -> void:
	var overlay := _overlay()
	var battle := Node.new()
	add_child(battle)
	var practice: Array[bool] = []
	var steps := _steps(2)
	steps[0].task(battle.renamed, func(is_on: bool) -> void: practice.append(is_on))
	overlay.offer(&"items", steps, battle)
	overlay.skip()
	assert_array(practice).is_equal([true, false])
	assert_int(battle.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
	overlay.offer(&"boss", steps, battle)
	battle.free()
	await await_idle_frame()
	assert_bool(overlay.is_showing()).is_false()


func test_a_task_reported_twice_moves_the_guide_on_once() -> void:
	# Hiding a button while it is being pressed makes Godot report the press again.
	var overlay := _overlay()
	var button: Button = auto_free(Button.new())
	add_child(button)
	var again: Array[bool] = [true]
	button.pressed.connect(
		func() -> void:
			if again[0]:
				again[0] = false
				button.pressed.emit()
	)
	var steps := _steps(3)
	steps[0].task(button.pressed)
	overlay.offer(&"map", steps)
	button.pressed.emit()
	assert_int(overlay.current_step()).is_equal(1)


func test_only_a_task_lets_touches_through_and_only_where_it_points() -> void:
	var overlay := _overlay()
	var button: Button = auto_free(Button.new())
	var away: Button = auto_free(Button.new())
	for spot: Array in [[button, Vector2(100, 200)], [away, Vector2(600, 200)]]:
		add_child(spot[0] as Button)
		(spot[0] as Button).position = spot[1]
		(spot[0] as Button).size = Vector2(120, 80)
	overlay.move_to_front()
	var inside := Vector2(150, 240)
	var outside := Vector2(650, 240)
	var steps: Array[GuideStep] = [
		GuideStep.make("GUIDE_NEXT", button),
		GuideStep.make("GUIDE_NEXT", button).task(button.renamed),
		GuideStep.make("GUIDE_NEXT", button).task(away.pressed).anywhere(),
	]
	overlay.offer(&"map", steps)
	assert_bool(overlay._has_point(inside)).is_true()
	overlay.next()
	assert_bool(overlay._has_point(inside)).is_false()
	assert_bool(overlay._has_point(outside)).is_true()
	# A swipe that starts in the frame may leave it, until the finger is lifted.
	_touch(inside, true)
	assert_bool(overlay._has_point(outside)).is_false()
	_touch(outside, false)
	await await_idle_frame()
	assert_bool(overlay._has_point(outside)).is_true()
	button.renamed.emit()
	assert_int(overlay.current_step()).is_equal(2)
	assert_bool(overlay._has_point(outside)).is_false()
