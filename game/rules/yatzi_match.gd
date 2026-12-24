class_name YatziMatch
extends RefCounted
## The state of one game: dice, held dice, rolls used and the score sheet. Knows nothing about
## how the dice are thrown or shown: [method begin_roll] takes the roll, [method finish_roll]
## brings the result. A roll that was interrupted (app closed) is saved as such.

## Values of the five dice; 0 before the first roll of the game.
var dice := PackedInt32Array([0, 0, 0, 0, 0])
var held: Array[bool] = [false, false, false, false, false]
var rolls_used := 0
var is_rolling := false
## Filled fields: category to points.
var scores: Dictionary[int, int] = {}


func rolls_left() -> int:
	return YatziRules.ROLLS - rolls_used


func can_roll() -> bool:
	return not is_rolling and rolls_left() > 0 and not is_finished() and held.has(false)


func begin_roll() -> void:
	if can_roll():
		rolls_used += 1
		is_rolling = true


func finish_roll(values: PackedInt32Array) -> void:
	if is_rolling:
		dice = values.duplicate()
		is_rolling = false


## True while the current throw can be held or scored.
func has_throw() -> bool:
	return rolls_used > 0 and not is_rolling and not is_finished()


## Returns whether the die could be held or released.
func toggle_hold(index: int) -> bool:
	if not has_throw() or rolls_left() == 0:
		return false
	held[index] = not held[index]
	return true


## Indices of the dice that are not held.
func free_dice() -> Array[int]:
	var free: Array[int] = []
	for i in held.size():
		if not held[i]:
			free.append(i)
	return free


func is_open(category: YatziRules.Category) -> bool:
	return not scores.has(category)


## Points written into [param category]; 0 while it is open.
func points_in(category: YatziRules.Category) -> int:
	return scores.get(category, 0)


func can_score(category: YatziRules.Category) -> bool:
	return has_throw() and is_open(category)


## What the current throw is worth in [param category].
func potential(category: YatziRules.Category) -> int:
	return YatziRules.score(category, dice)


## Writes the current throw into the sheet and starts the next round. Returns the points, or -1
## if that is not possible.
func score(category: YatziRules.Category) -> int:
	if not can_score(category):
		return -1
	var points := potential(category)
	scores[category] = points
	rolls_used = 0
	held.fill(false)
	return points


## 1 to 13.
func round_number() -> int:
	return mini(scores.size() + 1, YatziRules.ROUNDS)


func is_finished() -> bool:
	return scores.size() == YatziRules.ROUNDS


func upper_sum() -> int:
	var sum := 0
	for category in scores:
		if category < YatziRules.UPPER:
			sum += scores[category]
	return sum


func bonus() -> int:
	return YatziRules.BONUS if upper_sum() >= YatziRules.BONUS_FROM else 0


func total() -> int:
	var sum := bonus()
	for points: int in scores.values():
		sum += points
	return sum


## True once the player has done anything worth continuing.
func is_started() -> bool:
	return rolls_used > 0 or not scores.is_empty()


func to_dict() -> Dictionary:
	var stored := {}
	for category in scores:
		stored[str(category)] = scores[category]
	return {
		"dice": Array(dice),
		"held": Array(held),
		"rolls_used": rolls_used,
		"is_rolling": is_rolling,
		"scores": stored,
	}


## Reads [method to_dict] (also after JSON made floats of the numbers). Anything odd: a new game.
static func from_dict(data: Dictionary) -> YatziMatch:
	var game := YatziMatch.new()
	var stored_dice: Variant = data.get("dice")
	var stored_held: Variant = data.get("held")
	var stored_scores: Variant = data.get("scores")
	if not (stored_dice is Array and stored_held is Array and stored_scores is Dictionary):
		return game
	if (stored_dice as Array).size() != YatziRules.DICE:
		return game
	if (stored_held as Array).size() != YatziRules.DICE:
		return game
	for i in YatziRules.DICE:
		game.dice[i] = clampi(int((stored_dice as Array)[i] as float), 0, 6)
		game.held[i] = (stored_held as Array)[i] == true
	for key: String in stored_scores as Dictionary:
		var category := key.to_int()
		if category >= 0 and category < YatziRules.ROUNDS:
			game.scores[category] = int((stored_scores as Dictionary)[key] as float)
	game.rolls_used = clampi(int(data.get("rolls_used", 0) as float), 0, YatziRules.ROLLS)
	game.is_rolling = data.get("is_rolling", false) == true
	return game
