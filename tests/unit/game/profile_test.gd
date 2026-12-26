extends GdUnitTestSuite
## Progress: finished games fill the statistics, statistics unlock skins, and it all is saved.

const C := YatziRules.Category

var _save_game: SaveGameService


func before_test() -> void:
	_save_game = auto_free(SaveGameService.new())
	_save_game.save_dir = create_temp_dir("profile/%d" % Time.get_ticks_usec())


## A finished game with these dice in every round.
func _finished(dice: Array) -> YatziMatch:
	var game := YatziMatch.new()
	for category: YatziRules.Category in C.values():
		game.begin_roll()
		game.finish_roll(PackedInt32Array(dice))
		game.score(category)
	return game


func _ids(items: Array[Cosmetic]) -> Array:
	return items.map(func(item: Cosmetic) -> StringName: return item.id)


func test_one_skin_of_each_kind_is_free() -> void:
	var profile := Profile.new()
	for kind: Cosmetic.Kind in Cosmetic.Kind.values():
		var open := Catalog.of_kind(kind).filter(profile.is_unlocked)
		assert_array(_ids(open)).has_size(1)
		assert_object(profile.equipped(kind)).is_same(open[0])


func test_ids_are_unique_and_every_skin_has_its_files() -> void:
	var seen := {}
	for item in Catalog.all():
		assert_bool(seen.has(item.id)).is_false()
		seen[item.id] = true
		for path in item.files():
			(
				assert_bool(ResourceLoader.exists(path))
				. override_failure_message("missing: " + path)
				. is_true()
			)


## For a player who loves hippos: one of each kind, all of them soon to be had.
func test_there_are_hippos_of_every_kind() -> void:
	var profile := Profile.new()
	for i in 5:
		profile.record(_finished([1, 2, 2, 4, 6]))
	for kind: Cosmetic.Kind in Cosmetic.Kind.values():
		var hippos := Catalog.of_kind(kind).filter(
			func(item: Cosmetic) -> bool: return String(item.id).begins_with("hippo")
		)
		assert_array(hippos).has_size(1)
		assert_bool(profile.is_unlocked(hippos[0] as Cosmetic)).is_true()


func test_the_first_game_unlocks_something() -> void:
	var profile := Profile.new()
	assert_array(profile.record(_finished([1, 2, 2, 4, 6]))).is_not_empty()


func test_statistics_count_what_was_scored() -> void:
	var profile := Profile.new()
	var game := _finished([5, 5, 5, 5, 5])
	profile.record(game)
	assert_int(profile.stat(&"games")).is_equal(1)
	assert_int(profile.stat(&"points")).is_equal(game.total())
	assert_int(profile.stat(&"best")).is_equal(game.total())
	assert_int(profile.stat(&"yatzis")).is_equal(1)
	assert_int(profile.stat(&"four_of_a_kinds")).is_equal(1)
	assert_int(profile.stat(&"full_houses")).is_equal(0)
	assert_int(profile.stat(&"bonuses")).is_equal(0)
	profile.record(_finished([1, 1, 2, 3, 4]))
	assert_int(profile.stat(&"games")).is_equal(2)
	assert_int(profile.stat(&"small_straights")).is_equal(1)
	assert_int(profile.stat(&"best")).is_equal(game.total())


func test_an_unlock_is_reported_once() -> void:
	var profile := Profile.new()
	var first := _ids(profile.record(_finished([5, 5, 5, 5, 5])))
	assert_array(first).contains([&"kintsugi"])
	assert_array(_ids(profile.record(_finished([5, 5, 5, 5, 5])))).not_contains([&"kintsugi"])


func test_only_unlocked_skins_can_be_used() -> void:
	var profile := Profile.new()
	assert_bool(profile.equip(Catalog.find(&"meteorite"))).is_false()
	assert_str(String(profile.equipped(Cosmetic.Kind.DICE).id)).is_equal("porcelain")
	profile.admin_mode = true
	assert_bool(profile.equip(Catalog.find(&"meteorite"))).is_true()
	assert_str(String(profile.equipped(Cosmetic.Kind.DICE).id)).is_equal("meteorite")
	# Without admin mode the real progress counts again.
	profile.admin_mode = false
	assert_str(String(profile.equipped(Cosmetic.Kind.DICE).id)).is_equal("porcelain")


func test_saved_and_loaded() -> void:
	var profile := Profile.new()
	profile.record(_finished([5, 5, 5, 5, 5]))
	profile.equip(Catalog.find(&"kintsugi"))
	assert_int(profile.save_to(_save_game)).is_equal(OK)
	var copy := Profile.load_from(_save_game)
	assert_int(copy.stat(&"yatzis")).is_equal(1)
	assert_str(String(copy.equipped(Cosmetic.Kind.DICE).id)).is_equal("kintsugi")


func test_without_a_save_the_profile_is_new() -> void:
	assert_int(Profile.load_from(_save_game).stat(&"games")).is_equal(0)
	assert_int(Profile.load_from(null).stat(&"games")).is_equal(0)


func test_every_palette_is_readable() -> void:
	for item in Catalog.of_kind(Cosmetic.Kind.TABLE):
		var p := item.palette
		for pair: Array in [
			[p.ink, p.paper, 4.5],
			[p.ink, p.paper_alt, 4.5],
			[p.accent, p.paper, 3.0],
			[p.on_button, p.button, 3.0],
			[p.accent, p.paper_alt, 3.0],
		]:
			(
				assert_float(_contrast(pair[0] as Color, pair[1] as Color))
				. override_failure_message("%s: %s" % [item.id, pair])
				. is_greater_equal(pair[2] as float)
			)


## WCAG contrast ratio of two opaque colors.
func _contrast(a: Color, b: Color) -> float:
	var light := a.srgb_to_linear().get_luminance()
	var dark := b.srgb_to_linear().get_luminance()
	return (maxf(light, dark) + 0.05) / (minf(light, dark) + 0.05)
