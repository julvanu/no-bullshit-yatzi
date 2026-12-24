extends GdUnitTestSuite
## Scores of every category, by the usual 13-field rules.


func _score(category: YatziRules.Category, dice: Array) -> int:
	return YatziRules.score(category, PackedInt32Array(dice))


func test_upper_section_adds_the_matching_dice() -> void:
	assert_int(_score(YatziRules.Category.ONES, [1, 1, 3, 1, 6])).is_equal(3)
	assert_int(_score(YatziRules.Category.FOURS, [4, 2, 4, 1, 6])).is_equal(8)
	assert_int(_score(YatziRules.Category.SIXES, [6, 6, 6, 6, 6])).is_equal(30)
	assert_int(_score(YatziRules.Category.TWOS, [1, 3, 4, 5, 6])).is_equal(0)


func test_of_a_kind_adds_all_dice() -> void:
	assert_int(_score(YatziRules.Category.THREE_OF_A_KIND, [3, 3, 3, 4, 5])).is_equal(18)
	assert_int(_score(YatziRules.Category.THREE_OF_A_KIND, [3, 3, 2, 4, 5])).is_equal(0)
	assert_int(_score(YatziRules.Category.FOUR_OF_A_KIND, [2, 2, 2, 2, 5])).is_equal(13)
	assert_int(_score(YatziRules.Category.FOUR_OF_A_KIND, [2, 2, 2, 5, 5])).is_equal(0)
	assert_int(_score(YatziRules.Category.FOUR_OF_A_KIND, [2, 2, 2, 2, 2])).is_equal(10)


func test_full_house_needs_two_different_values() -> void:
	assert_int(_score(YatziRules.Category.FULL_HOUSE, [2, 5, 2, 5, 5])).is_equal(25)
	assert_int(_score(YatziRules.Category.FULL_HOUSE, [2, 5, 2, 5, 4])).is_equal(0)
	assert_int(_score(YatziRules.Category.FULL_HOUSE, [5, 5, 5, 5, 5])).is_equal(0)


func test_straights_in_any_order() -> void:
	assert_int(_score(YatziRules.Category.SMALL_STRAIGHT, [4, 1, 3, 2, 2])).is_equal(30)
	assert_int(_score(YatziRules.Category.SMALL_STRAIGHT, [6, 5, 3, 4, 1])).is_equal(30)
	assert_int(_score(YatziRules.Category.SMALL_STRAIGHT, [1, 2, 3, 5, 6])).is_equal(0)
	assert_int(_score(YatziRules.Category.LARGE_STRAIGHT, [5, 4, 3, 2, 1])).is_equal(40)
	assert_int(_score(YatziRules.Category.LARGE_STRAIGHT, [2, 3, 4, 5, 6])).is_equal(40)
	assert_int(_score(YatziRules.Category.LARGE_STRAIGHT, [1, 3, 4, 5, 6])).is_equal(0)


func test_yatzi_and_chance() -> void:
	assert_int(_score(YatziRules.Category.YATZI, [4, 4, 4, 4, 4])).is_equal(50)
	assert_int(_score(YatziRules.Category.YATZI, [4, 4, 4, 4, 1])).is_equal(0)
	assert_int(_score(YatziRules.Category.CHANCE, [1, 2, 4, 6, 6])).is_equal(19)


func test_dice_not_rolled_yet_score_nothing() -> void:
	for category: YatziRules.Category in YatziRules.Category.values():
		assert_int(_score(category, [0, 0, 0, 0, 0])).is_equal(0)
