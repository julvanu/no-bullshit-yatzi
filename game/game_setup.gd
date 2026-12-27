class_name GameSetup
extends RefCounted
## The game's boot hook: [BootScreen] calls [method on_boot] once at app start, before the main
## menu loads. Register here what must exist before any menu is shown:
## [codeblock]
## settings.register(&"game/difficulty", 1)
## save_game.schema_version = 2
## save_game.register_migration(1, func(data: Dictionary) -> Dictionary: return data)
## router.register(&"level_select", "res://game/level_select/level_select.tscn")
## [/codeblock]


static func on_boot(
	settings: SettingsService,
	_save_game: SaveGameService,
	_router: SceneRouterService,
	audio: AudioService
) -> void:
	settings.register(GameAudio.MUSIC, GameAudio.DEFAULT_THEME)
	settings.register(SoundSet.SETTING, SoundSet.DEFAULT)
	audio.add_child(GameAudio.new(audio, settings))
