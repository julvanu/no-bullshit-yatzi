class_name UiKit
extends RefCounted
## Helpers to build UI in code with the theme's type variations, instead of repeating the same
## property lines in every screen. A game can extend it with its own helpers
## ([code]class_name MyUi extends UiKit[/code]).

## Smallest width and height of a button, a comfortable touch target (48 dp).
const TOUCH_TARGET := 128


static func button(text: String, variation := &"", icon: Texture2D = null) -> AppButton:
	var b := AppButton.new()
	b.text = text
	b.theme_type_variation = variation
	b.icon = icon
	b.custom_minimum_size = Vector2(TOUCH_TARGET, TOUCH_TARGET)
	return b


## A button that only shows an icon.
static func icon_button(icon: Texture2D) -> AppButton:
	var b := button("", &"SecondaryButton", icon)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return b


## A centered, wrapping label that lets touches through. Switch [param translate] off for data
## (names, numbers).
static func label(text: String, variation := &"", translate := true) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not translate:
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l


## A label for running text: like [method label], but aligned to the left.
static func left_label(text: String, variation := &"", translate := true) -> Label:
	var l := label(text, variation, translate)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


## Children side by side, [param separation] pixels apart.
static func row(separation: int) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override(&"separation", separation)
	return box


## Children below each other, [param separation] pixels apart.
static func column(separation: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", separation)
	return box


## An invisible control that takes the free space of a column (or a row).
static func spacer(expand_vertical := true) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand_vertical:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


## Lets touches and drags on [param root] and every control below it reach a [ScrollContainer]
## above them, so a finger drag anywhere on a scrolling list scrolls it. Controls that stop
## pointer events (panels, buttons, bars) pass them on instead; buttons still react to taps, and
## a drag that starts scrolling cancels their press.
static func pass_touches(root: Control) -> void:
	if root.mouse_filter == Control.MOUSE_FILTER_STOP:
		root.mouse_filter = Control.MOUSE_FILTER_PASS
	for child in root.get_children():
		if child is Control:
			pass_touches(child as Control)


## A full-screen content root that respects the display's safe area.
static func safe_root(parent: Control, margin := 40) -> SafeAreaContainer:
	var root := SafeAreaContainer.new()
	root.margin = margin
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(root)
	return root
