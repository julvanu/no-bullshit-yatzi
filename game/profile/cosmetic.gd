class_name Cosmetic
extends RefCounted
## A skin the player can use: a set of dice, a wooden board or a background. It is unlocked for
## good once the statistic [member stat] reaches [member goal] ([Profile]).

enum Kind { DICE, BOARD, TABLE }

const _THUMB_PREFIX: Dictionary[Kind, String] = {
	Kind.DICE: "dice", Kind.BOARD: "board", Kind.TABLE: "table"
}

var kind: Kind
var id: StringName
## Translation key of the name.
var name_key: String
## Empty: free from the start.
var stat: StringName
var goal: int
## Dice only: how strongly the skin glows (it then has an emission texture).
var glow := 0.0
## Tables only.
var palette: TablePalette


static func make(
	of_kind: Kind, item_id: StringName, item_name: String, needs := &"", amount := 0
) -> Cosmetic:
	var item := Cosmetic.new()
	item.kind = of_kind
	item.id = item_id
	item.name_key = item_name
	item.stat = needs
	item.goal = amount
	return item


func is_free() -> bool:
	return stat.is_empty()


func thumb_path() -> String:
	return "res://assets/textures/thumbs/%s_%s.png" % [_THUMB_PREFIX[kind], id]


## The texture [param map] of this skin: "albedo", "normal", "orm" or "emission".
func texture_path(map := "albedo") -> String:
	match kind:
		Kind.DICE:
			return "res://assets/textures/dice/%s_%s.png" % [id, map]
		Kind.BOARD:
			return "res://assets/textures/boards/%s_%s.jpg" % [id, map]
	return "res://assets/textures/tables/%s.jpg" % id


## Every file the skin needs.
func files() -> PackedStringArray:
	var paths := PackedStringArray([thumb_path(), texture_path()])
	if kind != Kind.TABLE:
		paths.append(texture_path("normal"))
	if kind == Kind.DICE:
		paths.append(texture_path("orm"))
		if glow > 0.0:
			paths.append(texture_path("emission"))
	return paths
