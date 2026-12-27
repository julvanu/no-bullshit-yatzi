class_name BootScreen
extends LoadingScreen
## First scene of the app (project main scene). It looks like the Android splash screen (same
## background colour and logo) and doubles as the first loading screen: the SceneRouter keeps it
## on screen while the main menu loads in the background, so the start is seamless.
## Services are ready at this point (autoloads initialize before the main scene).

## Scene id shown after boot.
const FIRST_SCENE := &"main_menu"


func _ready() -> void:
	super()
	var version: String = ProjectSettings.get_setting("application/config/version", "")
	Log.info("Boot v%s, Godot %s" % [version, Engine.get_version_info()["string"]], &"Boot")
	GameSetup.on_boot(Settings, SaveGame, SceneRouter, Audio)
	# Let the first frame render before work starts.
	await get_tree().process_frame
	SceneRouter.go_to(FIRST_SCENE, {}, true)
