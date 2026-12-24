class_name YatziRules
extends RefCounted
## The 13 fields of the score sheet and what a throw is worth in each of them.

enum Category {
	ONES,
	TWOS,
	THREES,
	FOURS,
	FIVES,
	SIXES,
	THREE_OF_A_KIND,
	FOUR_OF_A_KIND,
	FULL_HOUSE,
	SMALL_STRAIGHT,
	LARGE_STRAIGHT,
	YATZI,
	CHANCE,
}

const DICE := 5
const ROUNDS := 13
const ROLLS := 3
## The first six categories are the upper section.
const UPPER := 6
const BONUS_FROM := 63
const BONUS := 35

const _NAMES: Dictionary[Category, String] = {
	Category.ONES: "FIELD_ONES",
	Category.TWOS: "FIELD_TWOS",
	Category.THREES: "FIELD_THREES",
	Category.FOURS: "FIELD_FOURS",
	Category.FIVES: "FIELD_FIVES",
	Category.SIXES: "FIELD_SIXES",
	Category.THREE_OF_A_KIND: "FIELD_THREE_OF_A_KIND",
	Category.FOUR_OF_A_KIND: "FIELD_FOUR_OF_A_KIND",
	Category.FULL_HOUSE: "FIELD_FULL_HOUSE",
	Category.SMALL_STRAIGHT: "FIELD_SMALL_STRAIGHT",
	Category.LARGE_STRAIGHT: "FIELD_LARGE_STRAIGHT",
	Category.YATZI: "FIELD_YATZI",
	Category.CHANCE: "FIELD_CHANCE",
}


## Translation key of the field's name.
static func name_key(category: Category) -> String:
	return _NAMES[category]


static func is_upper(category: Category) -> bool:
	return category < UPPER


static func score(category: Category, dice: PackedInt32Array) -> int:
	if dice.size() != DICE or dice.has(0):
		return 0
	if is_upper(category):
		return dice.count(category + 1) * (category + 1)
	var most := 0
	var pairs := 0
	var sum := 0
	for value in range(1, 7):
		var count := dice.count(value)
		most = maxi(most, count)
		pairs += int(count == 2)
		sum += count * value
	var is_hit := true
	var worth := sum
	match category:
		Category.THREE_OF_A_KIND:
			is_hit = most >= 3
		Category.FOUR_OF_A_KIND:
			is_hit = most >= 4
		Category.FULL_HOUSE:
			is_hit = most == 3 and pairs == 1
			worth = 25
		Category.SMALL_STRAIGHT:
			is_hit = _longest_run(dice) >= 4
			worth = 30
		Category.LARGE_STRAIGHT:
			is_hit = _longest_run(dice) >= 5
			worth = 40
		Category.YATZI:
			is_hit = most == DICE
			worth = 50
	return worth if is_hit else 0


static func _longest_run(dice: PackedInt32Array) -> int:
	var longest := 0
	var run := 0
	for value in range(1, 7):
		run = run + 1 if dice.has(value) else 0
		longest = maxi(longest, run)
	return longest
