class_name LoadingScreen
extends Control
## Shown by the SceneRouter while a scene loads in the background. Shows the logo (same as the
## splash) with a gentle pulse and a smoothed progress bar. Doesn't use any autoload, so it can
## be instantiated anywhere, including tests.

## How fast the displayed progress catches up with the real progress (higher = snappier).
const SMOOTHING := 8.0
const PULSE_SCALE := 1.04
const PULSE_SEC := 0.9

var _target := 0.0

@onready var _logo: TextureRect = %Logo
@onready var _bar: ProgressBar = %ProgressBar


func _ready() -> void:
	_bar.value = 0.0
	_logo.pivot_offset = _logo.size / 2.0
	var tween := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tween.tween_property(_logo, "scale", Vector2.ONE * PULSE_SCALE, PULSE_SEC)
	tween.tween_property(_logo, "scale", Vector2.ONE, PULSE_SEC)


func _process(delta: float) -> void:
	_bar.value = lerpf(_bar.value, _target, 1.0 - exp(-SMOOTHING * delta))


## Sets the real progress (0.0 to 1.0). Progress never goes backwards.
func set_progress(value: float) -> void:
	_target = clampf(value, _target, 1.0)


func get_progress() -> float:
	return _target
