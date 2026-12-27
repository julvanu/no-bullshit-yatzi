class_name StageSounds
extends Node
## Sound and vibration of the dice on a [DiceStage]. The harder the hit, the louder; every knock
## sounds a little different. The sounds come from the [SoundSet] chosen in the settings.

## In the cup the dice knock all the time: more than this is only noise.
const _KNOCK_PAUSE_MSEC := 24
const _VIBRATE_FROM := 0.45
const _VIBRATE_PAUSE_MSEC := 70

## Injected in tests; otherwise the autoloads are used.
var audio: AudioService
var platform: PlatformService
var settings: SettingsService

var _last_vibration := 0
var _last_knock := 0


func _init(stage: DiceStage) -> void:
	stage.knocked.connect(_on_knocked)


func _ready() -> void:
	if audio == null:
		audio = get_node_or_null(^"/root/Audio") as AudioService
	if settings == null:
		settings = get_node_or_null(^"/root/Settings") as SettingsService
	if platform == null:
		platform = get_node_or_null(^"/root/Platform") as PlatformService


## [param cue]: one of [constant SoundSet.CUES].
func play(cue: StringName, volume_db := 0.0) -> void:
	if audio != null:
		audio.play_sfx(SoundSet.chosen(settings).stream(cue), volume_db)


func buzz(msec: int) -> void:
	if platform != null:
		platform.vibrate(msec)


func _on_knocked(strength: float, surface: DiceStage.Surface) -> void:
	var now := Time.get_ticks_msec()
	if audio != null and now - _last_knock >= _KNOCK_PAUSE_MSEC:
		_last_knock = now
		var cue := &"table"
		if surface == DiceStage.Surface.DIE:
			cue = &"clack"
		elif surface == DiceStage.Surface.CUP:
			cue = &"cup"
		var stream := SoundSet.chosen(settings).stream(cue)
		audio.play_sfx(
			stream, linear_to_db(clampf(strength * 1.2, 0.08, 1.0)), randf_range(0.93, 1.08)
		)
	if strength > _VIBRATE_FROM and now - _last_vibration > _VIBRATE_PAUSE_MSEC:
		_last_vibration = now
		buzz(int(10.0 + strength * 16.0))
