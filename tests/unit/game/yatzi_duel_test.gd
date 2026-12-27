extends GdUnitTestSuite
## Two players on one phone: taking turns, the end, the winner, and saving in between.

const C := YatziRules.Category


## Fills every field of a sheet but [param open] (-1: all of them) with the same points.
func _fill(game: YatziMatch, points: int, open := -1) -> void:
	for category: YatziRules.Category in C.values():
		if category != open:
			game.scores[category] = points


func test_the_players_take_turns_on_their_own_sheets() -> void:
	var duel := YatziDuel.new()
	assert_int(duel.turn).is_equal(0)
	duel.current().begin_roll()
	duel.current().finish_roll(PackedInt32Array([1, 2, 3, 4, 6]))
	duel.current().score(C.CHANCE)
	duel.pass_on()
	assert_int(duel.turn).is_equal(1)
	assert_bool(duel.current().is_open(C.CHANCE)).is_true()
	assert_int(duel.current().rolls_left()).is_equal(YatziRules.ROLLS)
	assert_int(duel.other().total()).is_equal(16)
	duel.pass_on()
	assert_int(duel.turn).is_equal(0)
	assert_bool(duel.current().is_open(C.CHANCE)).is_false()


func test_it_ends_when_both_sheets_are_full() -> void:
	var duel := YatziDuel.new()
	assert_bool(duel.is_started()).is_false()
	_fill(duel.players[0], 10)
	assert_bool(duel.is_started()).is_true()
	assert_bool(duel.is_finished()).is_false()
	_fill(duel.players[1], 11)
	assert_bool(duel.is_finished()).is_true()


func test_more_points_win(
	first: int, second: int, winner: int, _test_parameters := [[10, 5, 0], [5, 10, 1], [7, 7, -1]]
) -> void:
	var duel := YatziDuel.new()
	_fill(duel.players[0], first)
	_fill(duel.players[1], second)
	assert_int(duel.winner()).is_equal(winner)


func test_it_survives_saving() -> void:
	var duel := YatziDuel.new()
	_fill(duel.players[0], 10, C.YATZI)
	duel.pass_on()
	duel.current().begin_roll()
	duel.current().finish_roll(PackedInt32Array([2, 2, 3, 4, 6]))
	var json: Dictionary = JSON.parse_string(JSON.stringify(duel.to_dict()))
	var read := YatziDuel.from_dict(json)
	assert_int(read.turn).is_equal(1)
	assert_int(read.other().total()).is_equal(duel.other().total())
	assert_array(read.current().dice).is_equal(duel.current().dice)
	assert_int(read.current().rolls_left()).is_equal(2)


## Never a turn that nobody can play: a new game, or the turn of the one who can.
func test_odd_data_does_not_lock_the_game() -> void:
	for odd: Dictionary in [{}, {"players": 3}, {"players": [1, 2]}, {"players": [{}]}]:
		assert_bool(YatziDuel.from_dict(odd).is_started()).is_false()
	var duel := YatziDuel.new()
	_fill(duel.players[0], 10)
	_fill(duel.players[1], 10, C.YATZI)
	var data := duel.to_dict()
	assert_int(YatziDuel.from_dict(data).turn).is_equal(1)
	data["turn"] = 7
	assert_int(YatziDuel.from_dict(data).turn).is_equal(1)
	_fill(duel.players[1], 10)
	assert_bool(YatziDuel.from_dict(duel.to_dict()).is_started()).is_false()
