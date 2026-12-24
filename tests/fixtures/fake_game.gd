class_name FakeGame
extends GameRoot
## Records the calls GameHost makes, for tests.

var calls: PackedStringArray = []
var started_with: Dictionary = {}
var loaded: Dictionary = {}
var value := 0
var handles_back := false


func start(params: Dictionary) -> void:
	calls.append("start")
	started_with = params


func pause() -> void:
	calls.append("pause")


func resume() -> void:
	calls.append("resume")


func get_save_data() -> Dictionary:
	return {"value": value}


func load_save_data(data: Dictionary) -> void:
	calls.append("load")
	loaded = data


func handle_back() -> bool:
	calls.append("back")
	return handles_back or super()
