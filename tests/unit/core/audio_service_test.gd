extends GdUnitTestSuite

var _audio: AudioService


func before_test() -> void:
	_audio = auto_free(AudioService.new())
	add_child(_audio)


func after_test() -> void:
	for bus: StringName in [
		AudioService.BUS_MASTER, AudioService.BUS_MUSIC, AudioService.BUS_SFX, AudioService.BUS_UI
	]:
		_audio.set_bus_volume(bus, 1.0)


func _silence() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(22050)
	wav.data = data
	return wav


func test_bus_layout_has_template_buses() -> void:
	for bus: StringName in [AudioService.BUS_MUSIC, AudioService.BUS_SFX, AudioService.BUS_UI]:
		assert_int(AudioServer.get_bus_index(bus)).is_greater(0)


func test_bus_volume_is_clamped_and_zero_mutes() -> void:
	_audio.set_bus_volume(AudioService.BUS_SFX, 0.5)
	assert_float(_audio.get_bus_volume(AudioService.BUS_SFX)).is_equal_approx(0.5, 0.001)
	_audio.set_bus_volume(AudioService.BUS_SFX, 0.0)
	assert_bool(AudioServer.is_bus_mute(AudioServer.get_bus_index(AudioService.BUS_SFX))).is_true()
	_audio.set_bus_volume(AudioService.BUS_SFX, 3.0)
	assert_float(_audio.get_bus_volume(AudioService.BUS_SFX)).is_equal_approx(1.0, 0.001)


func test_bus_volumes_follow_settings() -> void:
	var settings := SettingsService.new()
	settings.apply_to_engine = false
	settings.file_path = create_temp_dir("audio_test/%d" % Time.get_ticks_usec()).path_join(
		"settings.cfg"
	)
	add_child(settings)
	auto_free(settings)
	var audio: AudioService = auto_free(AudioService.new())
	audio.settings = settings
	add_child(audio)
	assert_float(audio.get_bus_volume(AudioService.BUS_MUSIC)).is_equal_approx(0.8, 0.001)
	settings.set_value(SettingsService.MUSIC_VOLUME, 0.25)
	assert_float(audio.get_bus_volume(AudioService.BUS_MUSIC)).is_equal_approx(0.25, 0.001)


func test_play_sfx_uses_sfx_bus() -> void:
	var player := _audio.play_sfx(_silence(), -3.0, 1.2)
	assert_str(String(player.bus)).is_equal(String(AudioService.BUS_SFX))
	assert_float(player.volume_db).is_equal(-3.0)
	assert_float(player.pitch_scale).is_equal_approx(1.2, 0.0001)


func test_music_switches_and_stops() -> void:
	var first := _silence()
	var second := _silence()
	_audio.play_music(first, 0.0)
	assert_object(_audio.current_music()).is_same(first)
	_audio.play_music(second, 0.0)
	assert_object(_audio.current_music()).is_same(second)
	_audio.stop_music(0.0)
	assert_bool(_audio.is_music_playing()).is_false()


func test_music_that_fades_out_can_come_back() -> void:
	var theme := _silence()
	theme.loop_mode = AudioStreamWAV.LOOP_FORWARD
	theme.loop_end = 11025
	_audio.play_music(theme, 0.0)
	_audio.stop_music(0.2)
	_audio.play_music(theme, 0.05)
	await await_millis(400)
	assert_object(_audio.current_music()).is_same(theme)


func test_buttons_play_the_click_of_the_app() -> void:
	var button: AppButton = auto_free(AppButton.new())
	button.audio = _audio
	add_child(button)
	_audio.click_sound = _silence()
	button.pressed.emit()
	assert_object((_audio.get_node(^"Ui") as AudioStreamPlayer).stream).is_same(_audio.click_sound)
