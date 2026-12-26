class_name SafeAreaContainer
extends MarginContainer
## Keeps its children inside the display's safe area (notches, rounded corners, system bars),
## plus [member margin] on every side. Use it as the root content container of a screen.
##
## It also keeps text fields in sight: a [LineEdit] or [TextEdit] inside it that gets the focus
## is scrolled into view (once the layout has settled, so a field that just appeared works too).
## Android draws the on-screen keyboard over the game without resizing it, so while the keyboard
## is open the content ends above it (scroll containers get shorter), the focused control is
## scrolled into view, and if it is still covered (a layout that cannot shrink), the content
## slides up just far enough ([member keyboard_offset]). All of it goes back when the keyboard
## closes.

## Space between a lifted text field and the top of the keyboard, in viewport pixels.
const KEYBOARD_GAP := 32.0
## How quickly the content follows the keyboard (higher is faster).
const KEYBOARD_FOLLOW := 14.0
## Frames between two looks at the safe area on a phone.
const SAFE_AREA_FRAMES := 15

## Extra margin in base-viewport pixels, added on top of the safe-area insets.
@export var margin := 64:
	set(value):
		margin = value
		if is_inside_tree():
			update_margins()

## How far the content is currently moved up for the keyboard, in viewport pixels.
var keyboard_offset := 0.0

var _insets := PackedInt32Array([0, 0, 0, 0])
## Viewport pixels the keyboard covers at the bottom; 0 without keyboard.
var _keyboard_inset := 0
var _keyboard_top := 0.0
var _keyboard_bottom := 0.0
var _keyboard_target := 0.0
var _animate := true
## Frames of work left to bring the focus into view: 2 = scroll it into view, 1 = measure.
var _reveal_step := 0
var _poll_keyboard := false
var _safe_area := Rect2i()
var _window := Vector2i.ZERO
var _keyboard_height := 0
var _keyboard_focus: Control


func _ready() -> void:
	get_viewport().size_changed.connect(update_margins)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	update_margins()
	_poll_keyboard = DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)
	set_process(_poll_keyboard)


func _process(delta: float) -> void:
	if _poll_keyboard:
		follow_keyboard(
			DisplayServer.virtual_keyboard_get_height(), DisplayServer.window_get_size()
		)
		if Engine.get_process_frames() % SAFE_AREA_FRAMES == 0:
			follow_safe_area(DisplayServer.get_display_safe_area(), DisplayServer.window_get_size())
	if _reveal_step > 0:
		_reveal()
	elif keyboard_offset != _keyboard_target:
		var offset := lerpf(
			keyboard_offset, _keyboard_target, clampf(delta * KEYBOARD_FOLLOW, 0, 1)
		)
		if absf(offset - _keyboard_target) < 1.0:
			offset = _keyboard_target
		_set_keyboard_offset(offset)
	elif not _poll_keyboard:
		set_process(false)


## Recomputes the margins from the current safe area.
func update_margins() -> void:
	_window = Vector2i.ZERO  # Whatever it was: the viewport changed.
	follow_safe_area(DisplayServer.get_display_safe_area(), DisplayServer.window_get_size())


## Sets the margins for the given visible and safe rects (viewport coordinates).
func apply_insets(visible_rect: Rect2, safe: Rect2) -> void:
	_insets[0] = ceili(safe.position.x - visible_rect.position.x)
	_insets[1] = ceili(safe.position.y - visible_rect.position.y)
	_insets[2] = ceili(visible_rect.end.x - safe.end.x)
	_insets[3] = ceili(visible_rect.end.y - safe.end.y)
	_apply_margins()


## Updates the margins if the display's safe area or the window (screen pixels) is not what it was.
## Android reports its bars late, and shows and hides them without resizing the viewport.
func follow_safe_area(safe_area: Rect2i, window: Vector2i) -> void:
	if safe_area == _safe_area and window == _window:
		return
	_safe_area = safe_area
	_window = window
	var visible_rect := get_viewport().get_visible_rect()
	apply_insets(visible_rect, PlatformService.compute_safe_rect(safe_area, window, visible_rect))


## Makes room for an on-screen keyboard of [param height] in a [param window] (screen pixels), if
## the height or the focus is not what it was.
## [br]Only counts while a text field has the focus: Godot keeps the last height when Android
## closes the keyboard without an animation (the game was opened from the launcher's search, for
## example), and every screen would end in the middle.
func follow_keyboard(height: int, window: Vector2i) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if not _is_text_field(focus):
		height = 0
	if height == _keyboard_height and focus == _keyboard_focus:
		return
	_keyboard_height = height
	_keyboard_focus = focus
	var visible_rect := get_viewport().get_visible_rect()
	var top := PlatformService.compute_keyboard_top(height, window, visible_rect)
	avoid_keyboard(top, visible_rect.end.y)


## Keeps the focused control inside this container out from under a keyboard that starts at
## [param keyboard_top] (viewport coordinates; [param bottom] is the viewport's bottom edge, so
## [code]keyboard_top == bottom[/code] means the keyboard is closed). Takes effect over the next
## frames; the content slides unless [param animate] is false.
func avoid_keyboard(keyboard_top: float, bottom: float, animate := true) -> void:
	_keyboard_top = keyboard_top
	_keyboard_bottom = bottom
	_keyboard_inset = maxi(ceili(bottom - keyboard_top), 0)
	_animate = animate
	_keyboard_target = 0.0
	_reveal_step = 2 if _keyboard_inset > 0 else 0
	if animate:
		_apply_margins()
	else:
		_set_keyboard_offset(0.0)
	set_process(true)


## How far to move content up so [param field] ends [constant KEYBOARD_GAP] above
## [param keyboard_top]: zero when the field is visible, never more than the keyboard is high.
static func keyboard_pan(field: Rect2, keyboard_top: float, bottom: float) -> float:
	var pan := field.end.y + KEYBOARD_GAP - keyboard_top
	return clampf(pan, 0.0, maxf(bottom - keyboard_top, 0.0))


## One step per frame, so the layout can settle in between: scroll the focused control into
## view, then lift the content if the control is still under the keyboard.
func _reveal() -> void:
	_reveal_step -= 1
	var focus := get_viewport().gui_get_focus_owner()
	if focus == null or not is_ancestor_of(focus):
		_reveal_step = 0
		return
	if _reveal_step == 1:
		var scroll := _scroll_around(focus)
		if scroll != null:
			scroll.ensure_control_visible(focus)
		return
	# The control's place without the current lift.
	var field := focus.get_global_rect()
	field.position.y += keyboard_offset
	_keyboard_target = keyboard_pan(field, _keyboard_top, _keyboard_bottom)
	if not _animate:
		_set_keyboard_offset(_keyboard_target)


func _on_focus_changed(control: Control) -> void:
	if _is_text_field(control) and is_ancestor_of(control):
		_reveal_step = 2
		set_process(true)


func _is_text_field(control: Control) -> bool:
	return control is LineEdit or control is TextEdit


func _scroll_around(control: Control) -> ScrollContainer:
	var node := control.get_parent()
	while node != null and node != self:
		if node is ScrollContainer:
			return node as ScrollContainer
		node = node.get_parent()
	return null


func _set_keyboard_offset(offset: float) -> void:
	keyboard_offset = offset
	_apply_margins()


func _apply_margins() -> void:
	var lift := roundi(keyboard_offset)
	var bottom := maxi(_insets[3], _keyboard_inset)
	add_theme_constant_override(&"margin_left", margin + _insets[0])
	add_theme_constant_override(&"margin_top", margin + _insets[1] - lift)
	add_theme_constant_override(&"margin_right", margin + _insets[2])
	add_theme_constant_override(&"margin_bottom", margin + bottom + lift)
