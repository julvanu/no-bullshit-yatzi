class_name GameAudio
extends Node
## Plays the music theme and gives the buttons the click of the [SoundSet], both as chosen in the
## settings. Lives below the [AudioService], so the music goes on from screen to screen. To add a
## theme: make it (tools/art/make_music.py), add its id here, a choice to
## `game/settings_rows.tscn` and its name to localization/strings.csv.

## Setting: one of [constant THEMES], or [constant OFF].
const MUSIC := &"game/music"
const OFF := "off"
const DEFAULT_THEME := "cafe"
const THEMES: Array[String] = ["cafe", "hippo", "night", "arcade"]
const _FOLDER := "res://assets/audio/music"

var audio: AudioService
var settings: SettingsService
var fade_sec := AudioService.DEFAULT_FADE_SEC


## The music of a theme, or null.
static func theme(id: String) -> AudioStream:
	return load("%s/%s.ogg" % [_FOLDER, id]) as AudioStream if id in THEMES else null


func _init(audio_service: AudioService, settings_service: SettingsService) -> void:
	audio = audio_service
	settings = settings_service


func _ready() -> void:
	settings.changed.connect(_on_setting_changed)
	_follow_music()
	audio.click_sound = SoundSet.chosen(settings).stream(&"click")


func _follow_music() -> void:
	var stream := theme(settings.get_value(MUSIC) as String)
	if stream != null:
		audio.play_music(stream, fade_sec)
	else:
		audio.stop_music(fade_sec)


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	if key == MUSIC:
		_follow_music()
	elif key == SoundSet.SETTING:
		var sounds := SoundSet.chosen(settings)
		audio.click_sound = sounds.stream(&"click")
		# So that the player hears what they chose.
		audio.play_sfx(sounds.stream(&"yatzi"))
