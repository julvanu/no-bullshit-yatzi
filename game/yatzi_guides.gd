class_name YatziGuides
extends RefCounted
## The first-time guides: the game itself, the game for two, the collection, music and sounds,
## and installing an update.

## First game: roll, hold, enter.
const BASICS := &"basics"
## The dice cup, for players who learned the game before there was one.
const CUP := &"cup"
## The first game for two.
const DUEL := &"duel"
## First visit to the collection.
const COLLECTION := &"collection"
## Where to choose music and sounds.
const SOUNDS := &"sounds"
## The first downloaded update.
const UPDATE := &"update"


static func basics(game: YatziGame) -> Array[GuideStep]:
	return [
		GuideStep.make("GUIDE_ROLL", game.hud.roll_button).task(game.throw_ended),
		GuideStep.make("GUIDE_HOLD", game.tray_rect).task(game.die_tapped).at_bottom(),
		GuideStep.make("GUIDE_ENTER", game.score_rect).at_bottom(),
	]


static func cup(game: YatziGame) -> Array[GuideStep]:
	return [GuideStep.make("GUIDE_CUP", game.hud.roll_button).task(game.throw_ended)]


static func duel(game: YatziGame) -> Array[GuideStep]:
	return [
		GuideStep.make("GUIDE_DUEL_TURNS", game.hud.sheet).at_bottom(),
		GuideStep.make("GUIDE_DUEL_SCORES", game.hud.score_paper()).at_bottom(),
	]


static func collection(tiles: Control) -> Array[GuideStep]:
	return [GuideStep.make("GUIDE_COLLECTION", tiles)]


static func sounds(settings_button: Control) -> Array[GuideStep]:
	return [GuideStep.make("GUIDE_SOUNDS", settings_button)]


static func update(button: Control) -> Array[GuideStep]:
	return [GuideStep.make("UPDATE_INSTALL_HINT", button)]
