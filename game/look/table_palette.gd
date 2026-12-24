class_name TablePalette
extends RefCounted
## The colors a background brings along: the score sheet, the buttons and the confetti are cut
## from the same papers, so changing the background changes the mood of the whole game.

var paper: Color
## The second sheet (lower section).
var paper_alt: Color
var ink: Color
## Points a throw would bring, and highlights. Readable on both papers.
var accent: Color
var button: Color
var on_button: Color
## Cut paper for lettering and confetti.
var scraps: PackedColorArray


static func make(
	papers: Array[String], ink_accent: Array[String], buttons: Array[String], cuts: Array[String]
) -> TablePalette:
	var p := TablePalette.new()
	p.paper = Color(papers[0])
	p.paper_alt = Color(papers[1])
	p.ink = Color(ink_accent[0])
	p.accent = Color(ink_accent[1])
	p.button = Color(buttons[0])
	p.on_button = Color(buttons[1])
	for cut in cuts:
		p.scraps.append(Color(cut))
	return p


## The scraps that stand out from [param ground].
func scraps_on(ground: Color) -> PackedColorArray:
	var visible := PackedColorArray()
	for scrap in scraps:
		var off := Vector3(scrap.r - ground.r, scrap.g - ground.g, scrap.b - ground.b)
		if off.length() > 0.25:
			visible.append(scrap)
	return visible


## Dark or light, whichever reads better on [param color].
static func text_on(color: Color) -> Color:
	return Color("14182e") if color.get_luminance() > 0.42 else Color("fffaf0")
