class_name YatziDuel
extends RefCounted
## Two players, one phone: a score sheet for each, and whose turn it is. Every player's turn is
## one round of their own [YatziMatch]; after it [method pass_on] hands over to the other.

const PLAYERS := 2

var players: Array[YatziMatch] = [YatziMatch.new(), YatziMatch.new()]
## Index of the player whose turn it is.
var turn := 0
## Who began; the other one begins the [method rematch].
var first := 0


func current() -> YatziMatch:
	return players[turn]


func other() -> YatziMatch:
	return players[1 - turn]


func pass_on() -> void:
	turn = 1 - turn


## True once either player has done anything worth continuing.
func is_started() -> bool:
	return players[0].is_started() or players[1].is_started()


func is_finished() -> bool:
	return players[0].is_finished() and players[1].is_finished()


## Index of the winner, or -1: a draw.
func winner() -> int:
	var lead := players[0].total() - players[1].total()
	if lead == 0:
		return -1
	return 0 if lead > 0 else 1


## The next game of the same two.
func rematch() -> YatziDuel:
	var next := YatziDuel.new()
	next.first = 1 - first
	next.turn = next.first
	return next


func to_dict() -> Dictionary:
	return {
		"players": [players[0].to_dict(), players[1].to_dict()],
		"turn": turn,
		"first": first,
	}


## Reads [method to_dict] (also after JSON made floats of the numbers). Anything odd: a new game.
static func from_dict(data: Dictionary) -> YatziDuel:
	var stored: Variant = data.get("players")
	if not stored is Array or (stored as Array).size() != PLAYERS:
		return YatziDuel.new()
	var duel := YatziDuel.new()
	for i in PLAYERS:
		var sheet: Variant = (stored as Array)[i]
		if not sheet is Dictionary:
			return YatziDuel.new()
		duel.players[i] = YatziMatch.from_dict(sheet as Dictionary)
	if duel.is_finished():
		return YatziDuel.new()
	duel.first = clampi(int(data.get("first", 0) as float), 0, PLAYERS - 1)
	duel.turn = clampi(int(data.get("turn", 0) as float), 0, PLAYERS - 1)
	if duel.current().is_finished():
		duel.pass_on()
	return duel
