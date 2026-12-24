extends Node
## Captures screenshots of the running app; used by tools/screenshot.sh, which registers this
## script as a temporary autoload through override.cfg. Never part of the project itself.
##
## Environment: SHOT_DIR (output folder), SHOT_TIMES (comma-separated seconds, e.g. "0.5,2").

var _times: PackedFloat64Array = []
var _elapsed := 0.0
var _index := 0
var _dir := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dir = OS.get_environment("SHOT_DIR")
	for part in OS.get_environment("SHOT_TIMES").split(",", false):
		_times.append(part.to_float())
	_times.sort()
	if _dir.is_empty() or _times.is_empty():
		push_error("screenshot_capture: SHOT_DIR and SHOT_TIMES must be set.")
		get_tree().quit(1)


func _process(delta: float) -> void:
	_elapsed += delta
	if _index < _times.size() and _elapsed >= _times[_index]:
		var image := get_viewport().get_texture().get_image()
		var path := _dir.path_join("shot_%05.2fs.png" % _times[_index])
		var err := image.save_png(path)
		print("SCREENSHOT ", path if err == OK else "failed: %s" % error_string(err))
		_index += 1
		if _index >= _times.size():
			get_tree().quit()
