class_name SkinTile
extends AppButton
## A skin as a swatch: dice stand free, boards and backgrounds are cut-out samples. Locked ones
## are only a silhouette in the dark with the progress towards them.

const SIDE := 160.0

var item: Cosmetic

var _palette: TablePalette
var _thumb: Texture2D
var _is_unlocked := false
var _is_used := false
var _is_shown := false
var _progress := ""


func _init(skin: Cosmetic) -> void:
	item = skin
	custom_minimum_size = Vector2(SIDE, SIDE)
	_thumb = load(skin.thumb_path()) as Texture2D
	tooltip_text = skin.name_key
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())


func _draw() -> void:
	if _palette == null:
		return
	var side := minf(size.x, size.y)
	var box := Rect2((size - Vector2.ONE * side) * 0.5, Vector2.ONE * side).grow(-14.0)
	var cut_seed := absi(hash(item.id)) % 997
	if _is_shown:
		CutPaper.draw_piece(
			get_canvas_item(), CutPaper.outline(box.grow(11.0), cut_seed, 6.0), _palette.ink
		)
	var tint := Color.WHITE if _is_unlocked else Color(0.34, 0.34, 0.42)
	if item.kind == Cosmetic.Kind.DICE:
		if _is_shown:
			CutPaper.draw_piece(
				get_canvas_item(), CutPaper.outline(box, cut_seed, 6.0), _palette.paper
			)
		draw_texture_rect(_thumb, box.grow(-6.0), false, tint)
	else:
		var points := CutPaper.outline(box, cut_seed, 6.0)
		var uvs := PackedVector2Array()
		for point in points:
			uvs.append((point - box.position) / box.size)
		draw_colored_polygon(points, tint, uvs, _thumb)
	if _is_used:
		_draw_tag(box, "")
	elif not _is_unlocked:
		_draw_tag(box, _progress)


func show_state(profile: Profile, shown: bool) -> void:
	_palette = profile.palette()
	_is_unlocked = profile.is_unlocked(item)
	_is_used = profile.equipped(item.kind) == item
	_is_shown = shown
	_progress = "%d/%d" % [mini(profile.stat(item.stat), item.goal), item.goal]
	queue_redraw()


func use_palette(palette: TablePalette) -> void:
	_palette = palette
	queue_redraw()


## A small label at the lower right corner.
func _draw_tag(box: Rect2, text_value: String) -> void:
	var font := get_theme_default_font()
	var width := font.get_string_size(text_value, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	if _is_used:
		width = 30.0
	var tag := Rect2(box.end - Vector2(width + 26, 46), Vector2(width + 30, 50))
	var fill := _palette.button if _is_used else _palette.paper
	var ink := _palette.on_button if _is_used else _palette.ink
	CutPaper.draw_piece(get_canvas_item(), CutPaper.outline(tag, 8, 3.0), fill)
	if _is_used:
		var c := tag.get_center()
		var check := PackedVector2Array(
			[c + Vector2(-13, 0), c + Vector2(-3, 11), c + Vector2(15, -12)]
		)
		draw_polyline(check, ink, 7.0, true)
	else:
		draw_string(
			font, tag.position + Vector2(13, 36), text_value, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, ink
		)
