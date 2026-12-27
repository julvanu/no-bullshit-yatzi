extends GdUnitTestSuite
## Music themes and sets of sound effects: complete, different from each other, chosen in the
## settings, heard at once, and explained in the menu once.

const PanelScene := preload("res://ui/components/settings/settings_panel.tscn")
const MenuScene := preload("res://game/menu/yatzi_menu.tscn")

var _settings: SettingsService
var _audio: AudioService


func before_test() -> void:
	_settings = auto_free(SettingsService.new())
	_settings.file_path = (create_temp_dir("sounds/%d" % Time.get_ticks_usec()).path_join(
		"settings.cfg"
	))
	_settings.apply_to_engine = false
	add_child(_settings)
	_audio = auto_free(AudioService.new())
	add_child(_audio)


## Boots as the app does, without fading.
func _boot() -> void:
	GameSetup.on_boot(_settings, null, null, _audio)
	for node in _audio.get_children():
		if node is GameAudio:
			(node as GameAudio).fade_sec = 0.0


func _row(key: StringName) -> SettingOption:
	var panel: SettingsPanel = auto_free(PanelScene.instantiate())
	panel.settings = _settings
	add_child(panel)
	for row in panel.find_children("*", "VBoxContainer", true, false):
		if row is SettingOption and (row as SettingOption).key == key:
			return row as SettingOption
	return null


func test_every_set_is_complete_and_its_own() -> void:
	var seen: Array[AudioStream] = []
	for id in SoundSet.IDS:
		var sounds := SoundSet.find(id)
		assert_str(sounds.id).is_equal(id)
		for cue in SoundSet.CUES:
			var stream := sounds.stream(cue)
			assert_object(stream).override_failure_message("%s: %s" % [id, cue]).is_not_null()
			assert_bool(stream in seen).is_false()
			seen.append(stream)
	assert_str(SoundSet.find("gone").id).is_equal(SoundSet.DEFAULT)


func test_every_theme_is_there_and_loops() -> void:
	for id in GameAudio.THEMES:
		var stream := GameAudio.theme(id) as AudioStreamOggVorbis
		assert_object(stream).override_failure_message(id).is_not_null()
		if stream != null:
			assert_bool(stream.loop).is_true()
			assert_float(stream.get_length()).is_greater(40.0)
	assert_object(GameAudio.theme(GameAudio.OFF)).is_null()


func test_the_music_follows_the_setting() -> void:
	_boot()
	assert_object(_audio.current_music()).is_not_null()
	assert_object(_audio.current_music()).is_same(GameAudio.theme(GameAudio.DEFAULT_THEME))
	_settings.set_value(GameAudio.MUSIC, "hippo")
	assert_object(_audio.current_music()).is_same(GameAudio.theme("hippo"))
	_settings.set_value(GameAudio.MUSIC, GameAudio.OFF)
	assert_bool(_audio.is_music_playing()).is_false()
	_settings.set_value(GameAudio.MUSIC, "night")
	assert_object(_audio.current_music()).is_same(GameAudio.theme("night"))


func test_no_music_from_the_start_if_it_is_off() -> void:
	_settings.register(GameAudio.MUSIC, GameAudio.DEFAULT_THEME)
	_settings.set_value(GameAudio.MUSIC, GameAudio.OFF)
	_boot()
	assert_bool(_audio.is_music_playing()).is_false()


func test_the_dice_and_the_buttons_follow_the_sound_set() -> void:
	_boot()
	assert_object(_audio.click_sound).is_same(SoundSet.find("wood").stream(&"click"))
	var stage: DiceStage = auto_free(DiceStage.new())
	var sounds := StageSounds.new(stage)
	sounds.audio = _audio
	sounds.settings = _settings
	add_child(auto_free(sounds) as StageSounds)
	_settings.set_value(SoundSet.SETTING, "glass")
	assert_object(_audio.click_sound).is_same(SoundSet.find("glass").stream(&"click"))
	# The choice is heard right away.
	assert_bool(_is_playing(&"glass", &"yatzi")).is_true()
	sounds.play(&"place")
	assert_bool(_is_playing(&"glass", &"place")).is_true()


func _is_playing(id: String, cue: StringName) -> bool:
	return _audio.get_children().any(
		func(node: Node) -> bool:
			return (
				node is AudioStreamPlayer
				and (node as AudioStreamPlayer).stream == SoundSet.find(id).stream(cue)
			)
	)


func test_the_settings_offer_every_theme_and_set() -> void:
	_boot()
	var music := _row(GameAudio.MUSIC)
	assert_array(music.values).is_equal(GameAudio.THEMES + ([GameAudio.OFF] as Array[String]))
	assert_int(music.selected).is_equal(0)
	music.choose(1)
	assert_str(_settings.get_value(GameAudio.MUSIC) as String).is_equal(GameAudio.THEMES[1])
	var sounds := _row(SoundSet.SETTING)
	assert_array(sounds.values).is_equal(SoundSet.IDS)
	sounds.choose(2)
	assert_str(_settings.get_value(SoundSet.SETTING) as String).is_equal(SoundSet.IDS[2])


func test_the_settings_have_a_volume_for_the_music() -> void:
	var panel: SettingsPanel = auto_free(PanelScene.instantiate())
	panel.settings = _settings
	add_child(panel)
	var keys: Array[StringName] = []
	for row in panel.find_children("*", "VBoxContainer", true, false):
		if row is SettingSlider:
			keys.append((row as SettingSlider).key)
	assert_array(keys).contains([SettingsService.MUSIC_VOLUME])


func test_the_menu_shows_once_where_to_choose() -> void:
	for is_first: bool in [true, false]:
		var menu: YatziMenu = auto_free(MenuScene.instantiate())
		menu.settings = _settings
		add_child(menu)
		assert_bool(menu.guides.current_id() == YatziGuides.SOUNDS).is_equal(is_first)
		if is_first:
			menu.on_back()
			assert_bool(menu.guides.is_showing()).is_false()
	_settings.set_value(SettingsService.GUIDES_SEEN, PackedStringArray())
	var again: YatziMenu = auto_free(MenuScene.instantiate())
	again.settings = _settings
	add_child(again)
	assert_bool(again.guides.is_showing()).is_true()
