class_name Confetti
extends Control
## Scraps of cut paper that shoot up and tumble down over the screen.

const _PIECES := 90
const _GRAVITY := 1500.0
const _SECONDS := 3.0

var _colors := PackedColorArray()
var _at := PackedVector2Array()
var _speed := PackedVector2Array()
## Per piece: turn, turning speed, flip phase, flipping speed.
var _spin: Array[Vector4] = []
var _shapes: Array[PackedVector2Array] = []
var _time := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_process(false)


func _process(delta: float) -> void:
	_time += delta
	for i in _at.size():
		# Paper brakes in the air: it soon falls at a steady speed.
		var speed := _speed[i]
		speed.y += _GRAVITY * delta
		speed *= 1.0 - minf(2.3 * delta, 1.0)
		_speed[i] = speed
		_at[i] += (speed + Vector2(sin(_time * 3.0 + _spin[i].z) * 90.0, 0.0)) * delta
	queue_redraw()
	if _time > _SECONDS:
		set_process(false)
		_at.clear()


func _draw() -> void:
	var alpha := clampf((_SECONDS - _time) * 2.0, 0.0, 1.0)
	for i in _at.size():
		var spin := _spin[i]
		var flip := cos(spin.z + spin.w * _time)
		var squeezed := Vector2(signf(flip) * maxf(absf(flip), 0.08), 1.0)
		var color := _colors[i % _colors.size()]
		# The back of the paper is darker.
		color = color.darkened(0.22) if flip < 0.0 else color
		draw_set_transform(_at[i], spin.x + spin.y * _time, squeezed)
		draw_colored_polygon(_shapes[i], Color(color, alpha))


## Throws the scraps up from [param area] (coordinates of this control).
func burst(area: Rect2, colors: PackedColorArray) -> void:
	_colors = colors
	_time = 0.0
	_at.clear()
	_speed.clear()
	_spin.clear()
	_shapes.clear()
	for i in _PIECES:
		var t := randf()
		_at.append(Vector2(lerpf(area.position.x, area.end.x, t), area.end.y - randf() * 80.0))
		_speed.append(
			Vector2((t - 0.5) * 900.0 + randf_range(-250, 250), randf_range(-3300, -1500))
		)
		_spin.append(Vector4(randf() * TAU, randf_range(-4, 4), randf() * TAU, randf_range(4, 11)))
		var half := Vector2(randf_range(11, 26), randf_range(9, 20))
		_shapes.append(CutPaper.outline(Rect2(-half, half * 2.0), i + 1, 6.0))
	set_process(true)
