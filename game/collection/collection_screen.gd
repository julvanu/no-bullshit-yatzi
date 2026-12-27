class_name CollectionScreen
extends ScreenBase
## All dice, boards and backgrounds. A tap shows the skin on the real table; if it is unlocked it
## is used from then on, otherwise the screen says what it takes.

const _TILE_COLUMNS := 5
const _PANEL_HEIGHT := 0.42
const _KINDS: Dictionary[Cosmetic.Kind, String] = {
	Cosmetic.Kind.DICE: "COLLECTION_DICE",
	Cosmetic.Kind.BOARD: "COLLECTION_BOARDS",
	Cosmetic.Kind.TABLE: "COLLECTION_TABLES",
}
## What to do for a skin; the second text is for "once".
const _GOALS: Dictionary[StringName, Array] = {
	&"games": ["UNLOCK_GAMES", "UNLOCK_GAMES_ONE"],
	&"points": ["UNLOCK_POINTS", "UNLOCK_POINTS"],
	&"best": ["UNLOCK_BEST", "UNLOCK_BEST"],
	&"bonuses": ["UNLOCK_BONUSES", "UNLOCK_BONUSES_ONE"],
	&"yatzis": ["UNLOCK_YATZIS", "UNLOCK_YATZIS_ONE"],
	&"full_houses": ["UNLOCK_FULL_HOUSES", "UNLOCK_FULL_HOUSES"],
	&"small_straights": ["UNLOCK_SMALL_STRAIGHTS", "UNLOCK_SMALL_STRAIGHTS"],
	&"large_straights": ["UNLOCK_LARGE_STRAIGHTS", "UNLOCK_LARGE_STRAIGHTS"],
	&"four_of_a_kinds": ["UNLOCK_FOURS", "UNLOCK_FOURS"],
}

## Injected in tests; otherwise the autoloads are used.
var save_game: SaveGameService
var settings: SettingsService
var profile: Profile
var guides := GuideOverlay.new()
var back_button := YatziUi.button("COMMON_BACK")

var _stage := DiceStage.new()
var _stage_space := Control.new()
var _panel := YatziUi.paper_panel(Color.WHITE, 37, Vector2(28, 28))
var _grid := GridContainer.new()
var _tabs: Dictionary[Cosmetic.Kind, AppButton] = {}
var _tiles: Dictionary[StringName, SkinTile] = {}
var _name_label := YatziUi.display_label("", 48)
var _state_label := YatziUi.label("", &"", false)
var _kind := Cosmetic.Kind.DICE
## The skin on the table; it may still be locked.
var _shown: Cosmetic


func _ready() -> void:
	super()
	if save_game == null:
		save_game = get_node_or_null(^"/root/SaveGame") as SaveGameService
	if settings == null:
		settings = get_node_or_null(^"/root/Settings") as SettingsService
	profile = Profile.load_from(save_game)
	profile.admin_mode = settings != null and settings.is_admin_mode()
	add_child(_stage)
	var sounds := StageSounds.new(_stage)
	sounds.settings = settings
	add_child(sounds)
	_stage.show_values(PackedInt32Array([6, 5, 3, 1, 2]), [])
	_build()
	open_kind(Cosmetic.Kind.DICE)
	guides.book.settings = settings
	add_child(guides)
	guides.offer(YatziGuides.COLLECTION, YatziGuides.collection(_grid))


func on_back() -> void:
	if guides.is_showing():
		guides.skip()
	else:
		super()


## Shows the shelf with one kind of skins.
func open_kind(kind: Cosmetic.Kind) -> void:
	_kind = kind
	for tile: SkinTile in _tiles.values():
		tile.queue_free()
	_tiles.clear()
	for item in Catalog.of_kind(kind):
		var tile := SkinTile.new(item)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile.pressed.connect(tap.bind(item))
		_grid.add_child(tile)
		_tiles[item.id] = tile
	# What was only being looked at goes back to the shelf.
	_shown = profile.equipped(kind)
	_stage.apply(profile)
	_refresh()


## Puts a skin on the table and, if it is unlocked, into use.
func tap(item: Cosmetic) -> void:
	_shown = item
	if profile.equip(item):
		profile.save_to(save_game)
	_stage.apply_skin(item)
	if item.kind == Cosmetic.Kind.DICE:
		_stage.throw([0, 1, 2, 3, 4])
	_refresh()


func shown() -> Cosmetic:
	return _shown


## What the line below the name says about a skin.
func describe(item: Cosmetic) -> String:
	if profile.equipped(item.kind) == item:
		return tr("COLLECTION_IN_USE")
	if profile.is_unlocked(item):
		return tr("COLLECTION_UNLOCKED")
	var goal := tr(_GOALS[item.stat][int(item.goal == 1)] as String)
	return goal % item.goal if goal.contains("%d") else goal


func _build() -> void:
	var root := YatziUi.safe_root(self, 32)
	var column := YatziUi.column(18)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(column)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back_button.pressed.connect(request_back)
	column.add_child(back_button)
	_stage_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_space.item_rect_changed.connect(_fit_stage)
	column.add_child(_stage_space)
	var tabs := YatziUi.row(18)
	column.add_child(tabs)
	for kind in _KINDS:
		var tab := YatziUi.button(_KINDS[kind])
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(open_kind.bind(kind))
		tabs.add_child(tab)
		_tabs[kind] = tab
	column.add_child(_panel)
	var shelf := YatziUi.column(10)
	_panel.add_child(shelf)
	shelf.add_child(_name_label)
	_state_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	shelf.add_child(_state_label)
	_grid.columns = _TILE_COLUMNS
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shelf.add_child(_grid)
	get_viewport().size_changed.connect(_size_panel)
	_size_panel()
	_fit_stage.call_deferred()


func _size_panel() -> void:
	_panel.custom_minimum_size.y = get_viewport().get_visible_rect().size.y * _PANEL_HEIGHT * 0.8


func _fit_stage() -> void:
	_stage.fit(_stage_space.get_global_rect())


func _refresh() -> void:
	var palette := profile.palette()
	if _shown.kind == Cosmetic.Kind.TABLE:
		palette = _shown.palette
	YatziUi.dress_button(back_button, palette.paper, palette.ink, 7)
	for kind in _tabs:
		var is_open := kind == _kind
		YatziUi.dress_button(
			_tabs[kind],
			palette.button if is_open else palette.paper_alt,
			palette.on_button if is_open else palette.ink,
			20 + kind
		)
		_tabs[kind].add_theme_font_size_override(&"font_size", 36)
	YatziUi.recolor_panel(_panel, palette.paper)
	_name_label.text = _shown.name_key
	_state_label.text = describe(_shown)
	for l: Label in [_name_label, _state_label]:
		l.add_theme_color_override(&"font_color", palette.ink)
	for tile: SkinTile in _tiles.values():
		tile.show_state(profile, tile.item == _shown)
		tile.use_palette(palette)
