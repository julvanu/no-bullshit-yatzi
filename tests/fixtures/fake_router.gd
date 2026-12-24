class_name FakeRouter
extends SceneRouterService
## Only remembers where it was asked to go. Give one to every [GameHost] in a test that may leave
## the game: without a router the host takes the real one, which opens the real main menu above
## all later tests, where it swallows their touches.

var asked: Array[StringName] = []


func go_to(id: StringName, _params: Dictionary = {}, _with_loading_screen := false) -> bool:
	asked.append(id)
	return true
