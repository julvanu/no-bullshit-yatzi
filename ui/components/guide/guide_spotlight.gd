class_name GuideSpotlight
extends Control
## The picture behind a guide's card ([GuideOverlay]): dims the screen except for the
## [member target], which gets a pulsing frame and an arrow from the card. Colors come from the
## theme type [constant ThemeBuilder.GUIDE_SPOTLIGHT].

## Space between the target and its frame.
const PAD := 18.0
const _PULSE_SPEED := 5.0
const _ARROW := Vector2(30.0, 36.0)

## What to highlight, in local coordinates; empty dims the whole screen.
var target := Rect2()
## The guide's card, where the arrow starts, in local coordinates.
var card := Rect2()

var _time := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Animates the frame; the [GuideOverlay] calls this while a guide is showing.
func advance(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var dim := get_theme_color(&"dim", ThemeBuilder.GUIDE_SPOTLIGHT)
	if not target.has_area():
		draw_rect(Rect2(Vector2.ZERO, size), dim)
		return
	var frame := get_theme_color(&"frame", ThemeBuilder.GUIDE_SPOTLIGHT)
	var pulse := 0.5 + 0.5 * sin(_time * _PULSE_SPEED)
	var hole := target.grow(PAD).intersection(Rect2(Vector2.ZERO, size).grow(-6.0))
	draw_rect(Rect2(0, 0, size.x, hole.position.y), dim)
	draw_rect(Rect2(0, hole.end.y, size.x, size.y - hole.end.y), dim)
	draw_rect(Rect2(0, hole.position.y, hole.position.x, hole.size.y), dim)
	draw_rect(Rect2(hole.end.x, hole.position.y, size.x - hole.end.x, hole.size.y), dim)
	draw_rect(hole.grow(6.0 + pulse * 8.0), Color(frame, 0.25 * (1.0 - pulse)), false, 6.0)
	draw_rect(hole, Color(frame, 0.9), false, 5.0)
	if not hole.intersects(card):
		_draw_arrow(hole, pulse, frame)


## An arrow from the card to the highlighted rectangle, bobbing towards it.
func _draw_arrow(hole: Rect2, pulse: float, color: Color) -> void:
	var below := card.position.y > hole.end.y
	var gap := 10.0 + pulse * 12.0
	var tip_y := hole.end.y + gap if below else hole.position.y - gap
	var x := clampf(hole.get_center().x, card.position.x + 60.0, card.end.x - 60.0)
	var tip := Vector2(x, tip_y)
	var back := _ARROW.y if below else -_ARROW.y
	draw_colored_polygon(
		PackedVector2Array([tip, tip + Vector2(-_ARROW.x, back), tip + Vector2(_ARROW.x, back)]),
		color
	)
