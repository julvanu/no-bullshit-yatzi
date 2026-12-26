class_name StageSounds
extends Node
## Sound and vibration of the dice on a [DiceStage]. The harder the hit, the louder; every knock
## sounds a little different.

const PLACE := preload("res://assets/audio/sfx/place.wav")
const _WOOD: Array[AudioStream] = [
	preload("res://assets/audio/sfx/wood_1.wav"),
	preload("res://assets/audio/sfx/wood_2.wav"),
	preload("res://assets/audio/sfx/wood_3.wav"),
	preload("res://assets/audio/sfx/wood_4.wav"),
]
const _CLACK: Array[AudioStream] = [
	preload("res://assets/audio/sfx/clack_1.wav"),
	preload("res://assets/audio/sfx/clack_2.wav"),
	preload("res://assets/audio/sfx/clack_3.wav"),
]
const _CUP: Array[AudioStream] = [
	preload("res://assets/audio/sfx/cup_1.wav"),
	preload("res://assets/audio/sfx/cup_2.wav"),
	preload("res://assets/audio/sfx/cup_3.wav"),
]
## In the cup the dice knock all the time: more than this is only noise.
const _KNOCK_PAUSE_MSEC := 24
const _VIBRATE_FROM := 0.45
const _VIBRATE_PAUSE_MSEC := 70

## Injected in tests; otherwise the autoloads are used.
var audio: AudioService
var platform: PlatformService

var _last_vibration := 0
var _last_knock := 0


func _init(stage: DiceStage) -> void:
	stage.knocked.connect(_on_knocked)


func _ready() -> void:
	if audio == null:
		audio = get_node_or_null(^"/root/Audio") as AudioService
	if platform == null:
		platform = get_node_or_null(^"/root/Platform") as PlatformService


func play(stream: AudioStream, volume_db := 0.0) -> void:
	if audio != null:
		audio.play_sfx(stream, volume_db)


func buzz(msec: int) -> void:
	if platform != null:
		platform.vibrate(msec)


func _on_knocked(strength: float, surface: DiceStage.Surface) -> void:
	var now := Time.get_ticks_msec()
	if audio != null and now - _last_knock >= _KNOCK_PAUSE_MSEC:
		_last_knock = now
		var sounds := _WOOD
		if surface == DiceStage.Surface.DIE:
			sounds = _CLACK
		elif surface == DiceStage.Surface.CUP:
			sounds = _CUP
		var stream: AudioStream = sounds.pick_random()
		audio.play_sfx(
			stream, linear_to_db(clampf(strength * 1.2, 0.08, 1.0)), randf_range(0.93, 1.08)
		)
	if strength > _VIBRATE_FROM and now - _last_vibration > _VIBRATE_PAUSE_MSEC:
		_last_vibration = now
		buzz(int(10.0 + strength * 16.0))
