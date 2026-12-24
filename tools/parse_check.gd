extends Node
## Loads every project script, scene and resource so that parse errors, strict-typing
## violations and broken references surface headlessly.
##
## Usage: godot --headless --path . --scene res://tools/parse_check.tscn
## Runs as a scene (not with --script) so that autoload names like `Log` are known.
## Prints one "PARSE_CHECK_FAIL <path>" line per failure and exits with code 1 on failure.

const EXTENSIONS: PackedStringArray = ["gd", "tscn", "tres", "gdshader"]
const SKIP_DIRS: PackedStringArray = [
	"res://addons", "res://.godot", "res://reports", "res://build", "res://android"
]


func _ready() -> void:
	var files: PackedStringArray = []
	_collect("res://", files)
	# Reloading this running script crashes the GDScript VM; it was parsed at startup anyway.
	var skip: PackedStringArray = [(get_script() as Script).resource_path, scene_file_path]
	var failures := 0
	for path in files:
		if path in skip:
			continue
		for dep in ResourceLoader.get_dependencies(path):
			var dep_path := dep.get_slice("::", dep.get_slice_count("::") - 1)
			if not ResourceLoader.exists(dep_path):
				print("PARSE_CHECK_FAIL ", path, " (missing dependency ", dep_path, ")")
				failures += 1
		var res: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		var script := res as GDScript
		if (
			res == null
			or (script != null and not script.can_instantiate() and not script.is_abstract())
		):
			print("PARSE_CHECK_FAIL ", path)
			failures += 1
	print("parse_check: %d files, %d failures" % [files.size(), failures])
	get_tree().quit(1 if failures > 0 else 0)


func _collect(dir_path: String, out: PackedStringArray) -> void:
	if dir_path.trim_suffix("/") in SKIP_DIRS:
		return
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		if not sub.begins_with("."):
			_collect(dir_path.path_join(sub), out)
	for file in dir.get_files():
		if file.get_extension() in EXTENSIONS:
			out.append(dir_path.path_join(file))
