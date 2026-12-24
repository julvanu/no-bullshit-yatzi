extends SceneTree
## Writes every stored property of the project's scenes (per node) and resources, one line each,
## so that tools/export_check.sh can compare the exported game with the project. Run it once on
## the project and once on the exported pack (`--main-pack`) with the same list of files:
##
##   godot --headless --path . -s res://tools/export_check.gd -- list <list file>
##   godot --headless --path . -s res://tools/export_check.gd -- dump <list file> <out file>
##   godot --headless --main-pack game.pck -s /abs/tools/export_check.gd -- dump <list> <out>
##
## `list` writes the scenes and resources the export includes (not the folders the export
## presets exclude).

## Folders the export presets leave out (export_presets.cfg, exclude_filter).
const NOT_EXPORTED: Array[String] = [
	"res://.godot",
	"res://addons/gdUnit4",
	"res://build",
	"res://docs",
	"res://tests",
	"res://tools"
]
const EXTENSIONS: Array[String] = ["tscn", "tres"]
## How deep embedded resources (sub-resources) are written out.
const MAX_DEPTH := 3
## Editor-only hints the export recomputes (the anchors themselves are compared).
const EDITOR_HINTS: Array[String] = ["anchors_preset"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var ok := false
	if args.size() == 2 and args[0] == "list":
		ok = _write(args[1], _find_files("res://"))
	elif args.size() == 3 and args[0] == "dump":
		ok = _write(args[2], _dump_all(_read_lines(args[1])))
	else:
		printerr("usage: -- list <list file> | -- dump <list file> <out file>")
	quit(0 if ok else 1)


func _find_files(dir_path: String) -> PackedStringArray:
	var found := PackedStringArray()
	for sub in DirAccess.get_directories_at(dir_path):
		var sub_path := dir_path.path_join(sub)
		if not NOT_EXPORTED.has(sub_path) and not sub.begins_with("."):
			found.append_array(_find_files(sub_path))
	for file in DirAccess.get_files_at(dir_path):
		if EXTENSIONS.has(file.get_extension()):
			found.append(dir_path.path_join(file))
	found.sort()
	return found


func _dump_all(paths: PackedStringArray) -> PackedStringArray:
	var lines := PackedStringArray()
	for path in paths:
		if path.is_empty():
			continue
		var res := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if res == null:
			lines.append("%s: not loadable" % path)
		elif res is PackedScene:
			lines.append_array(_dump_scene(path, (res as PackedScene).get_state()))
		else:
			lines.append_array(_dump_resource(path, res, 0))
	return lines


func _dump_scene(path: String, state: SceneState) -> PackedStringArray:
	var lines := PackedStringArray()
	for node in state.get_node_count():
		var where := "%s %s" % [path, state.get_node_path(node)]
		# Nodes of an inherited or instanced scene have no type of their own.
		if not String(state.get_node_type(node)).is_empty():
			lines.append("%s type=%s" % [where, state.get_node_type(node)])
		for p in state.get_node_property_count(node):
			var prop_name := String(state.get_node_property_name(node, p))
			if EDITOR_HINTS.has(prop_name):
				continue
			var value := _text(state.get_node_property_value(node, p), 0)
			lines.append("%s %s=%s" % [where, prop_name, value])
	return lines


func _dump_resource(where: String, res: Resource, depth: int) -> PackedStringArray:
	var lines := PackedStringArray()
	for prop in res.get_property_list():
		if (prop["usage"] as int) & PROPERTY_USAGE_STORAGE == 0:
			continue
		var prop_name := prop["name"] as String
		if prop_name in ["resource_path", "resource_local_to_scene", "script"]:
			continue
		lines.append("%s %s=%s" % [where, prop_name, _text(res.get(prop_name), depth)])
	return lines


## A value as text: resources from files by path, embedded resources by their properties.
func _text(value: Variant, depth: int) -> String:
	if value is Resource:
		var res := value as Resource
		if not res.resource_path.is_empty() and not res.resource_path.contains("::"):
			return "<%s %s>" % [res.get_class(), res.resource_path]
		if depth >= MAX_DEPTH:
			return "<%s>" % res.get_class()
		return "<%s {%s}>" % [res.get_class(), "; ".join(_dump_resource("", res, depth + 1))]
	if value is Object:
		return "<%s>" % (value as Object).get_class()
	return var_to_str(value).replace("\n", " ")


func _read_lines(path: String) -> PackedStringArray:
	return FileAccess.get_file_as_string(path).split("\n", false)


func _write(path: String, lines: PackedStringArray) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("cannot write %s" % path)
		return false
	file.store_string("\n".join(lines) + "\n")
	return true
