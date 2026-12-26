extends GdUnitTestSuite
## Every screen uses the whole display: whatever Android reports about its keyboard and its bars,
## no screen may end in the middle with nothing below.

const SCREENS: Array[String] = [
	"res://game/menu/yatzi_menu.tscn",
	"res://game/collection/collection_screen.tscn",
	"res://ui/screens/settings/settings_screen.tscn",
	"res://ui/screens/credits/credits_screen.tscn",
	"res://game/game_root.tscn",
]
const PauseOverlayScene := preload("res://ui/components/pause_overlay/pause_overlay.tscn")
const PHONES: Array[Vector2i] = [Vector2i(1080, 1920), Vector2i(1080, 2400)]
## The lowest button has to end in this last part of the screen.
const BOTTOM := 0.92


func _open(scene: PackedScene, size: Vector2i) -> Node:
	var viewport: SubViewport = auto_free(SubViewport.new())
	viewport.size = size
	viewport.own_world_3d = true
	add_child(viewport)
	var screen := scene.instantiate()
	viewport.add_child(screen)
	if screen is GameRoot:
		(screen as GameRoot).start({})
	await _frames(3)
	return screen


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _safe_areas(screen: Node) -> Array[SafeAreaContainer]:
	var found: Array[SafeAreaContainer] = []
	for node in screen.find_children("*", "MarginContainer", true, false):
		if node is SafeAreaContainer:
			found.append(node as SafeAreaContainer)
	return found


## Where the lowest button ends; what a list scrolls does not count.
func _lowest_button(screen: Node) -> float:
	var lowest := 0.0
	for node in screen.find_children("*", "BaseButton", true, false):
		var button := node as BaseButton
		if button.is_visible_in_tree() and not _is_scrolled(button):
			lowest = maxf(lowest, button.get_global_rect().end.y)
	return lowest


func _is_scrolled(control: Control) -> bool:
	var node := control.get_parent()
	while node != null and not node is ScrollContainer:
		node = node.get_parent()
	return node != null


func _check_reaches_the_bottom(screen: Node, height: int, what: String) -> void:
	(
		assert_float(_lowest_button(screen))
		. override_failure_message(
			"%s: the buttons end at %d of %d px" % [what, _lowest_button(screen), height]
		)
		. is_between(height * BOTTOM, height as float)
	)


## Godot keeps the last height of the keyboard when Android closes it without an animation, for
## example when the game is opened from the launcher's search.
func test_screens_ignore_a_keyboard_that_nobody_types_on() -> void:
	for path in SCREENS:
		for size in PHONES:
			var screen := await _open(load(path) as PackedScene, size)
			for area in _safe_areas(screen):
				area.follow_keyboard(roundi(size.y * 0.42), size)
			await _frames(40)
			_check_reaches_the_bottom(screen, size.y, "%s on %s" % [path, size])


func test_screens_ignore_a_safe_area_of_half_the_screen() -> void:
	for path in SCREENS:
		for size in PHONES:
			var screen := await _open(load(path) as PackedScene, size)
			for area in _safe_areas(screen):
				area.follow_safe_area(Rect2i(0, 0, size.x, roundi(size.y * 0.5)), size)
			await _frames(4)
			_check_reaches_the_bottom(screen, size.y, "%s on %s" % [path, size])


func test_the_dice_stay_in_sight_with_a_keyboard_that_nobody_types_on() -> void:
	for size in PHONES:
		var game := await _open(load(SCREENS[4]) as PackedScene, size) as YatziGame
		game.hud.follow_keyboard(roundi(size.y * 0.42), size)
		await _frames(40)
		var table := game.stage.table_rect()
		assert_bool(table.intersects(game.hud.sheet.get_global_rect())).is_false()
		assert_bool(Rect2(Vector2.ZERO, size).encloses(table)).is_true()
		assert_float(table.size.y).is_greater(size.y * 0.2)


func test_the_pause_menu_stays_in_the_middle() -> void:
	for size in PHONES:
		var overlay := await _open(PauseOverlayScene, size) as PauseOverlay
		overlay.open()
		(overlay.get_node(^"%SettingsButton") as Button).pressed.emit()
		await _frames(3)
		var scroll := overlay.get_node(^"%Scroll") as Control
		var place := scroll.get_global_rect()
		for area in _safe_areas(overlay):
			area.follow_keyboard(roundi(size.y * 0.42), size)
		await _frames(40)
		assert_that(scroll.get_global_rect()).is_equal(place)


## Every shelf of the collection fits, and the table does not move from one to the next.
func test_the_shelves_fit_and_keep_the_table_in_place() -> void:
	for phone in PHONES:
		var screen := (
			await _open(load("res://game/collection/collection_screen.tscn") as PackedScene, phone)
			as CollectionScreen
		)
		var tables: Array[Rect2] = []
		for kind: Cosmetic.Kind in Cosmetic.Kind.values():
			screen.open_kind(kind)
			await _frames(3)
			tables.append(screen._stage.table_rect())
			for node in screen.find_children("*", "BaseButton", true, false):
				var button := node as BaseButton
				if button.is_visible_in_tree():
					(
						assert_bool(Rect2(Vector2.ZERO, phone).encloses(button.get_global_rect()))
						. override_failure_message(
							"%s, shelf %d: %s" % [phone, kind, button.get_global_rect()]
						)
						. is_true()
					)
		assert_vector(tables[1].size).is_equal_approx(tables[0].size, Vector2.ONE)
		assert_vector(tables[2].size).is_equal_approx(tables[0].size, Vector2.ONE)
