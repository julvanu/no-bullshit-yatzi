extends GdUnitTestSuite
## One game: three rolls a round, holding dice, 13 rounds, bonus, saving.

const C := YatziRules.Category


func _rolled(values: Array) -> YatziMatch:
	var game := YatziMatch.new()
	game.begin_roll()
	game.finish_roll(PackedInt32Array(values))
	return game


func test_three_rolls_per_round() -> void:
	var game := YatziMatch.new()
	assert_bool(game.can_score(C.CHANCE)).is_false()
	for i in 3:
		assert_int(game.rolls_left()).is_equal(3 - i)
		assert_bool(game.can_roll()).is_true()
		game.begin_roll()
		assert_bool(game.can_roll()).is_false()
		assert_bool(game.can_score(C.CHANCE)).is_false()
		game.finish_roll(PackedInt32Array([1, 2, 3, 4, 6]))
	assert_bool(game.can_roll()).is_false()
	assert_bool(game.can_score(C.CHANCE)).is_true()


func test_held_dice_stay() -> void:
	var game := _rolled([6, 6, 1, 2, 3])
	game.toggle_hold(0)
	game.toggle_hold(1)
	assert_array(game.free_dice()).is_equal([2, 3, 4])
	game.toggle_hold(1)
	assert_array(game.free_dice()).is_equal([1, 2, 3, 4])
	for i in range(1, 5):
		game.toggle_hold(i)
	assert_bool(game.can_roll()).is_false()


func test_dice_cannot_be_held_before_the_first_roll() -> void:
	var game := YatziMatch.new()
	assert_bool(game.toggle_hold(0)).is_false()
	assert_array(game.free_dice()).is_equal([0, 1, 2, 3, 4])


func test_scoring_starts_the_next_round() -> void:
	var game := _rolled([5, 5, 5, 2, 2])
	game.toggle_hold(0)
	assert_int(game.round_number()).is_equal(1)
	assert_int(game.score(C.FULL_HOUSE)).is_equal(25)
	assert_int(game.round_number()).is_equal(2)
	assert_int(game.rolls_left()).is_equal(3)
	assert_array(game.free_dice()).is_equal([0, 1, 2, 3, 4])
	assert_int(game.total()).is_equal(25)
	# A field is filled once.
	game.begin_roll()
	game.finish_roll(PackedInt32Array([5, 5, 5, 3, 3]))
	assert_bool(game.can_score(C.FULL_HOUSE)).is_false()
	assert_int(game.score(C.FULL_HOUSE)).is_equal(-1)
	assert_int(game.total()).is_equal(25)


func test_bonus_from_63_points() -> void:
	var game := YatziMatch.new()
	for value in range(1, 7):
		game.begin_roll()
		game.finish_roll(PackedInt32Array([value, value, value, value % 6 + 1, value % 6 + 1]))
		if value == 6:
			assert_int(game.upper_sum()).is_equal(45)
			assert_int(game.bonus()).is_equal(0)
		game.score(value - 1 as YatziRules.Category)
	assert_int(game.upper_sum()).is_equal(63)
	assert_int(game.bonus()).is_equal(35)
	assert_int(game.total()).is_equal(98)


func test_finished_after_thirteen_rounds() -> void:
	var game := YatziMatch.new()
	for category: YatziRules.Category in C.values():
		assert_bool(game.is_finished()).is_false()
		game.begin_roll()
		game.finish_roll(PackedInt32Array([1, 2, 3, 4, 6]))
		game.score(category)
	assert_bool(game.is_finished()).is_true()
	assert_bool(game.can_roll()).is_false()


func test_survives_saving_as_json() -> void:
	var game := _rolled([5, 5, 5, 2, 2])
	game.score(C.FULL_HOUSE)
	game.begin_roll()
	game.finish_roll(PackedInt32Array([1, 6, 6, 3, 4]))
	game.toggle_hold(1)
	var stored: Dictionary = JSON.parse_string(JSON.stringify(game.to_dict()))
	var copy := YatziMatch.from_dict(stored)
	assert_dict(copy.to_dict()).is_equal(game.to_dict())
	assert_int(copy.total()).is_equal(25)
	assert_array(copy.free_dice()).is_equal([0, 2, 3, 4])
	assert_int(copy.rolls_left()).is_equal(2)


func test_a_roll_interrupted_by_closing_the_app_is_neither_lost_nor_free() -> void:
	var game := YatziMatch.new()
	game.begin_roll()
	var copy := YatziMatch.from_dict(game.to_dict())
	assert_bool(copy.is_rolling).is_true()
	assert_int(copy.rolls_left()).is_equal(2)
	copy.finish_roll(PackedInt32Array([1, 2, 3, 4, 5]))
	assert_bool(copy.can_score(C.LARGE_STRAIGHT)).is_true()


func test_damaged_save_starts_a_new_game() -> void:
	for data: Dictionary in [{}, {"dice": [9, 1]}, {"dice": "x", "scores": 3}]:
		var game := YatziMatch.from_dict(data)
		assert_int(game.round_number()).is_equal(1)
		assert_int(game.rolls_left()).is_equal(3)
