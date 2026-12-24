class_name SceneRegistry
extends Resource
## Maps scene ids to scene files for the `SceneRouter` autoload.
## The app's registry is core/scenes/scene_registry.tres. Add a game's scenes there, or call
## [code]SceneRouter.register(&"id", "res://path.tscn")[/code] at runtime.

## Scene id → path of a .tscn file.
@export var scenes: Dictionary[StringName, String] = {}


func has_scene(id: StringName) -> bool:
	return scenes.has(id)


func get_path_for(id: StringName) -> String:
	return scenes.get(id, "")
