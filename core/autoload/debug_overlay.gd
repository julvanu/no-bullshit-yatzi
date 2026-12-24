class_name DebugOverlayService
extends CanvasLayer
## Performance overlay for debug builds: FPS, frame time, draw calls, video memory, static
## memory and node count. Toggle with F3 (input action `toggle_debug_overlay`) or the setting
## "Show performance overlay" ([constant SettingsService.SHOW_FPS]). Release builds never show it.

const UPDATE_INTERVAL_SEC := 0.25
const OVERLAY_LAYER := 120

## Injected in tests; otherwise the autoload is used.
var settings: SettingsService
## Shows the overlay in release builds too (tests).
var force_enabled := false

var _label: Label
var _elapsed := 0.0


func _ready() -> void:
	layer = OVERLAY_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_process(false)
	if not (OS.is_debug_build() or force_enabled):
		set_process_unhandled_input(false)
		return
	if settings == null:
		settings = get_node_or_null(^"/root/Settings") as SettingsService
	_build_ui()
	if settings != null:
		settings.changed.connect(_on_setting_changed)
		var shown: bool = settings.get_value(SettingsService.SHOW_FPS)
		set_shown(shown)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_debug_overlay"):
		get_viewport().set_input_as_handled()
		if settings != null:
			settings.set_value(SettingsService.SHOW_FPS, not visible)
		else:
			set_shown(not visible)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= UPDATE_INTERVAL_SEC:
		_elapsed = 0.0
		_refresh()


func set_shown(shown: bool) -> void:
	if _label == null:
		return
	visible = shown
	set_process(shown)
	if shown:
		_refresh()


## The overlay text for the given measurements.
static func format_stats(
	fps: float, frame_ms: float, draw_calls: int, video_mb: float, static_mb: float, nodes: int
) -> String:
	return (
		"%d FPS  %.1f ms\n%d draw calls\nVRAM %.0f MB  RAM %.0f MB\n%d nodes"
		% [roundi(fps), frame_ms, draw_calls, video_mb, static_mb, nodes]
	)


func get_text() -> String:
	return _label.text if _label != null else ""


func _refresh() -> void:
	var mb := 1024.0 * 1024.0
	_label.text = format_stats(
		Performance.get_monitor(Performance.TIME_FPS),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / mb,
		Performance.get_monitor(Performance.MEMORY_STATIC) / mb,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	)


func _build_ui() -> void:
	var safe_area := SafeAreaContainer.new()
	safe_area.margin = 16
	safe_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(safe_area)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0, 0, 0, 0.55)
	background.set_corner_radius_all(12)
	background.set_content_margin_all(16)
	panel.add_theme_stylebox_override(&"panel", background)
	safe_area.add_child(panel)
	_label = Label.new()
	_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_label.add_theme_font_size_override(&"font_size", 28)
	_label.add_theme_color_override(&"font_color", Color(0.6, 1.0, 0.6))
	panel.add_child(_label)


func _on_setting_changed(key: StringName, value: Variant) -> void:
	if key == SettingsService.SHOW_FPS:
		var shown: bool = value
		set_shown(shown)
