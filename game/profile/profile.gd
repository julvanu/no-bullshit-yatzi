class_name Profile
extends RefCounted
## What stays between games: statistics, and which skins are in use. Skins unlock through the
## statistics alone, so there is nothing to collect, spend or lose. Saved in its own
## [SaveGameService] slot.

const SLOT := "profile"
const _FIELD_STATS: Dictionary[YatziRules.Category, StringName] = {
	YatziRules.Category.FOUR_OF_A_KIND: &"four_of_a_kinds",
	YatziRules.Category.FULL_HOUSE: &"full_houses",
	YatziRules.Category.SMALL_STRAIGHT: &"small_straights",
	YatziRules.Category.LARGE_STRAIGHT: &"large_straights",
	YatziRules.Category.YATZI: &"yatzis",
}

## Everything is unlocked while this is on ([member GameRoot.admin_mode]); never saved.
var admin_mode := false

var _stats: Dictionary[StringName, int] = {}
var _equipped: Dictionary[int, StringName] = {}


static func load_from(save_game: SaveGameService) -> Profile:
	var profile := Profile.new()
	if save_game == null or not save_game.has_slot(SLOT):
		return profile
	var data := save_game.load_slot(SLOT)
	var stats: Dictionary = data.get("stats", {})
	for key: String in stats:
		profile._stats[StringName(key)] = int(stats[key] as float)
	var equipped_ids: Dictionary = data.get("equipped", {})
	for key: String in equipped_ids:
		profile._equipped[key.to_int()] = StringName(equipped_ids[key] as String)
	return profile


func save_to(save_game: SaveGameService) -> Error:
	if save_game == null:
		return OK
	var stats := {}
	for key in _stats:
		stats[String(key)] = _stats[key]
	var ids := {}
	for kind in _equipped:
		ids[str(kind)] = String(_equipped[kind])
	return save_game.save_slot(SLOT, {"stats": stats, "equipped": ids})


## Statistics: games, points (all games together), best, bonuses, yatzis, full_houses,
## small_straights, large_straights, four_of_a_kinds.
func stat(key: StringName) -> int:
	return _stats.get(key, 0)


## Adds a finished game. Returns the skins it unlocked.
func record(game: YatziMatch) -> Array[Cosmetic]:
	var locked := Catalog.all().filter(func(item: Cosmetic) -> bool: return not _is_earned(item))
	_add(&"games", 1)
	_add(&"points", game.total())
	_add(&"bonuses", int(game.bonus() > 0))
	for category: YatziRules.Category in _FIELD_STATS:
		_add(_FIELD_STATS[category], int(game.points_in(category) > 0))
	_stats[&"best"] = maxi(stat(&"best"), game.total())
	return locked.filter(_is_earned)


func is_unlocked(item: Cosmetic) -> bool:
	return admin_mode or _is_earned(item)


## The skin in use.
func equipped(kind: Cosmetic.Kind) -> Cosmetic:
	var id: StringName = _equipped.get(kind, &"")
	var item := Catalog.find(id)
	return item if item != null and is_unlocked(item) else Catalog.starter(kind)


## Uses a skin; false if it is still locked.
func equip(item: Cosmetic) -> bool:
	if not is_unlocked(item):
		return false
	_equipped[item.kind] = item.id
	return true


func palette() -> TablePalette:
	return equipped(Cosmetic.Kind.TABLE).palette


func _is_earned(item: Cosmetic) -> bool:
	return item.is_free() or stat(item.stat) >= item.goal


func _add(key: StringName, amount: int) -> void:
	_stats[key] = stat(key) + amount
