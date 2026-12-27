class_name AudioService
extends Node
## Audio buses, music with crossfade and pooled sound effects. Use the `Audio` autoload:
## [codeblock]
## Audio.play_music(preload("res://assets/audio/music/menu.ogg"))
## Audio.play_sfx(preload("res://assets/audio/sfx/click.wav"))
## [/codeblock]
## Buses (see assets/audio/default_bus_layout.tres): Master, Music, SFX, UI.
## Bus volumes follow the volume settings of the `Settings` autoload automatically.
## Positional sound belongs to the game: use AudioStreamPlayer2D/3D on the "SFX" bus.

const BUS_MASTER := &"Master"
const BUS_MUSIC := &"Music"
const BUS_SFX := &"SFX"
const BUS_UI := &"UI"
const SFX_POOL_SIZE := 12
const DEFAULT_FADE_SEC := 0.6
const _LAST_MIX_MSEC := 150

const SETTING_TO_BUS: Dictionary[StringName, StringName] = {
	SettingsService.MASTER_VOLUME: BUS_MASTER,
	SettingsService.MUSIC_VOLUME: BUS_MUSIC,
	SettingsService.SFX_VOLUME: BUS_SFX,
	SettingsService.UI_VOLUME: BUS_UI,
}

## Source of the bus volumes. Defaults to the `Settings` autoload; tests inject their own.
var settings: SettingsService
## What every [AppButton] without its own sound plays; a game may exchange it.
var click_sound: AudioStream = preload("res://assets/audio/ui/click.wav")

var _music_players: Array[AudioStreamPlayer] = []
var _active_music := 0
var _music_tween: Tween
var _sfx_players: Array[AudioStreamPlayer] = []
var _next_sfx := 0
var _ui_player: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		_music_players.append(_create_player("Music%d" % i, BUS_MUSIC))
	for i in SFX_POOL_SIZE:
		_sfx_players.append(_create_player("Sfx%d" % i, BUS_SFX))
	_ui_player = _create_player("Ui", BUS_UI)
	if settings == null:
		settings = get_node_or_null(^"/root/Settings") as SettingsService
	if settings != null:
		settings.changed.connect(_on_setting_changed)
		for key in SETTING_TO_BUS:
			set_bus_volume(SETTING_TO_BUS[key], settings.get_value(key) as float)


## The app closes: the audio thread lets go of a stream only after its next mixes (some 25 ms
## each), and what it still holds by then is reported as leaked.
func _exit_tree() -> void:
	# The players have left the tree before, so none of them is playing any more.
	var had_music := false
	for player in _music_players:
		had_music = had_music or player.stream != null
		player.stream = null
	if had_music:
		OS.delay_msec(_LAST_MIX_MSEC)


## Sets a bus volume from 0.0 (muted) to 1.0 (full).
func set_bus_volume(bus: StringName, linear: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		push_warning("Unknown audio bus: %s" % bus)
		return
	var value := clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(index, is_zero_approx(value))
	AudioServer.set_bus_volume_linear(index, value)


func get_bus_volume(bus: StringName) -> float:
	var index := AudioServer.get_bus_index(bus)
	if index < 0 or AudioServer.is_bus_mute(index):
		return 0.0
	return AudioServer.get_bus_volume_linear(index)


## Plays [param stream] as music, crossfading from the current track. Goes on with it if the same
## stream is already playing. Loop the stream via its import settings.
func play_music(stream: AudioStream, fade_sec := DEFAULT_FADE_SEC) -> void:
	var current := _music_players[_active_music]
	if current.playing and current.stream == stream:
		# It may be on its way out ([method stop_music]).
		_fade(current, 1.0, _music_players[1 - _active_music], fade_sec)
		return
	_active_music = 1 - _active_music
	var next := _music_players[_active_music]
	next.stream = stream
	next.volume_linear = 0.0 if fade_sec > 0.0 else 1.0
	next.play()
	_fade(next, 1.0, current, fade_sec)


## Fades out and stops the music.
func stop_music(fade_sec := DEFAULT_FADE_SEC) -> void:
	_fade(null, 0.0, _music_players[_active_music], fade_sec)


func is_music_playing() -> bool:
	return _music_players[_active_music].playing


## The stream of the current music track, or null.
func current_music() -> AudioStream:
	var player := _music_players[_active_music]
	return player.stream if player.playing else null


## Plays a sound effect on the SFX bus and returns the player used. Reuses a free player from
## the pool; if all are busy, the oldest sound is cut off.
func play_sfx(stream: AudioStream, volume_db := 0.0, pitch_scale := 1.0) -> AudioStreamPlayer:
	var player := _free_sfx_player()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.play()
	return player


## Plays a UI sound (button clicks etc.) on the UI bus.
func play_ui(stream: AudioStream) -> void:
	_ui_player.stream = stream
	_ui_player.play()


## Plays the click of a button ([member click_sound]).
func play_click() -> void:
	play_ui(click_sound)


func _create_player(player_name: String, bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	player.bus = bus
	add_child(player)
	return player


func _free_sfx_player() -> AudioStreamPlayer:
	for player in _sfx_players:
		if not player.playing:
			return player
	var oldest := _sfx_players[_next_sfx]
	_next_sfx = (_next_sfx + 1) % _sfx_players.size()
	return oldest


func _fade(
	fade_in: AudioStreamPlayer, target: float, fade_out: AudioStreamPlayer, sec: float
) -> void:
	if _music_tween != null:
		_music_tween.kill()
	if sec <= 0.0:
		if fade_in != null:
			fade_in.volume_linear = target
		if fade_out != null and fade_out != fade_in:
			fade_out.stop()
		return
	_music_tween = create_tween().set_parallel()
	if fade_in != null:
		_music_tween.tween_property(fade_in, "volume_linear", target, sec)
	if fade_out != null and fade_out.playing:
		_music_tween.tween_property(fade_out, "volume_linear", 0.0, sec)
		_music_tween.chain().tween_callback(fade_out.stop)


func _on_setting_changed(key: StringName, value: Variant) -> void:
	if SETTING_TO_BUS.has(key):
		set_bus_volume(SETTING_TO_BUS[key], value as float)
