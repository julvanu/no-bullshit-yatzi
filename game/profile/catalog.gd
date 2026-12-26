class_name Catalog
extends RefCounted
## Every skin there is, in the order of the collection, with what it takes to get it. To add
## one: paint it (tools/art/), add a line here and its name to localization/strings.csv.

static var _items: Array[Cosmetic] = []


static func all() -> Array[Cosmetic]:
	if _items.is_empty():
		_items.append_array(_dice())
		_items.append_array(_boards())
		_items.append_array(_tables())
	return _items


static func of_kind(kind: Cosmetic.Kind) -> Array[Cosmetic]:
	return all().filter(func(item: Cosmetic) -> bool: return item.kind == kind)


## The skin with this id, or null.
static func find(id: StringName) -> Cosmetic:
	for item in all():
		if item.id == id:
			return item
	return null


## The free skin of a kind.
static func starter(kind: Cosmetic.Kind) -> Cosmetic:
	return of_kind(kind)[0]


static func _dice() -> Array[Cosmetic]:
	var k := Cosmetic.Kind.DICE
	var amber := Cosmetic.make(k, &"amber", "ITEM_AMBER", &"large_straights", 3)
	amber.glow = 1.0
	var meteorite := Cosmetic.make(k, &"meteorite", "ITEM_METEORITE", &"yatzis", 5)
	meteorite.glow = 2.2
	return [
		Cosmetic.make(k, &"porcelain", "ITEM_PORCELAIN"),
		Cosmetic.make(k, &"terrazzo", "ITEM_TERRAZZO", &"games", 1),
		Cosmetic.make(k, &"hippo_herd", "ITEM_HIPPO_HERD", &"games", 2),
		Cosmetic.make(k, &"memphis", "ITEM_MEMPHIS", &"full_houses", 3),
		Cosmetic.make(k, &"kintsugi", "ITEM_KINTSUGI", &"yatzis", 1),
		Cosmetic.make(k, &"halftone", "ITEM_HALFTONE", &"points", 1500),
		Cosmetic.make(k, &"delft", "ITEM_DELFT", &"best", 200),
		amber,
		meteorite,
	]


static func _boards() -> Array[Cosmetic]:
	var k := Cosmetic.Kind.BOARD
	return [
		Cosmetic.make(k, &"walnut", "ITEM_WALNUT"),
		Cosmetic.make(k, &"birch", "ITEM_BIRCH", &"games", 3),
		Cosmetic.make(k, &"hippo_inlay", "ITEM_HIPPO_INLAY", &"games", 4),
		Cosmetic.make(k, &"herringbone", "ITEM_HERRINGBONE", &"bonuses", 1),
		Cosmetic.make(k, &"yakisugi", "ITEM_YAKISUGI", &"four_of_a_kinds", 5),
		Cosmetic.make(k, &"cubes", "ITEM_CUBES", &"points", 5000),
		Cosmetic.make(k, &"sunburst", "ITEM_SUNBURST", &"best", 300),
	]


static func _tables() -> Array[Cosmetic]:
	var k := Cosmetic.Kind.TABLE
	var items: Array[Cosmetic] = [
		Cosmetic.make(k, &"cutouts", "ITEM_CUTOUTS"),
		Cosmetic.make(k, &"evening", "ITEM_EVENING", &"points", 500),
		Cosmetic.make(k, &"hippo_river", "ITEM_HIPPO_RIVER", &"games", 5),
		Cosmetic.make(k, &"suminagashi", "ITEM_SUMINAGASHI", &"small_straights", 5),
		Cosmetic.make(k, &"marbled", "ITEM_MARBLED", &"best", 250),
		Cosmetic.make(k, &"pebbles", "ITEM_PEBBLES", &"games", 10),
		Cosmetic.make(k, &"linocut", "ITEM_LINOCUT", &"games", 40),
	]
	var palettes: Array[TablePalette] = [
		TablePalette.make(
			["fffdf6", "f9cf55"],
			["14245f", "c22a14"],
			["d93a22", "fffdf6"],
			["f7a8c4", "f7c948", "e8442e", "9ed8c0", "fffdf6"]
		),
		TablePalette.make(
			["fff1dc", "ffc1cc"],
			["1b1b52", "b3224c"],
			["ffe35c", "1b1b52"],
			["ffe35c", "ff5a4e", "27a6a4", "7a4fd0", "fff1dc"]
		),
		TablePalette.make(
			["fdf6ec", "f8cdd8"],
			["3a2a4d", "b02a5b"],
			["5b4478", "fdf6ec"],
			["f27fa3", "f7c948", "9c86b4", "7cc063", "fdf6ec"]
		),
		TablePalette.make(
			["f7f6ef", "cfe0e4"],
			["182338", "a83420"],
			["182338", "f7f6ef"],
			["33527a", "c9472f", "f7f6ef", "4e86a0", "182338"]
		),
		TablePalette.make(
			["f8ecd5", "f6cfc0"],
			["0d2230", "a32a1b"],
			["1a6b69", "fff7e6"],
			["c23b2a", "e8a33a", "1f7a78", "f2e6cf", "123a4d"]
		),
		TablePalette.make(
			["f6f1e5", "f3bdb8"],
			["17352f", "a5341c"],
			["17453f", "f6f1e5"],
			["e4694a", "f0b23c", "31597d", "f3b7b4", "17453f"]
		),
		TablePalette.make(
			["123836", "1d4a47"],
			["f7ecd2", "f8b48c"],
			["f5cf8e", "0d2b2a"],
			["f28f6b", "f5cf8e", "bfe3c0", "7cc7b8", "f7ecd2"]
		),
	]
	for i in items.size():
		items[i].palette = palettes[i]
	return items
