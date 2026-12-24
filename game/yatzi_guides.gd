class_name YatziGuides
extends RefCounted
## The first-time guides: the game itself, and the collection.

## First game: roll, hold, enter.
const BASICS := &"basics"
## First visit to the collection.
const COLLECTION := &"collection"


static func basics(game: YatziGame) -> Array[GuideStep]:
	return [
		GuideStep.make("GUIDE_ROLL", game.hud.roll_button).task(game.throw_ended),
		GuideStep.make("GUIDE_HOLD", game.tray_rect).task(game.die_tapped),
		GuideStep.make("GUIDE_ENTER", game.hud.sheet),
	]


static func collection(tiles: Control) -> Array[GuideStep]:
	return [GuideStep.make("GUIDE_COLLECTION", tiles)]
