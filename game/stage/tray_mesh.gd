class_name TrayMesh
extends RefCounted
## Builds a wooden tray: a rounded rectangle with a soft rim and a sunken floor, swept from one
## cross-section. The wood is projected from above, so grain and inlays run through the tray and
## the dice rest as if both were cut from one board. Vertex colors darken the corners.

## World units the board textures cover (tools/art/make_boards.py).
const TEXTURE_UNITS := 11.0
const RIM := 0.5
const HEIGHT := 0.85
const FLOOR := 0.24
const _EDGE := 0.16
const _CORNER_STEPS := 10


## [param size] is the outer size, [param offset] the tray's place on the board texture.
static func build(size: Vector2, corner: float, offset: Vector2) -> ArrayMesh:
	var profile := _profile()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := (_CORNER_STEPS + 1) * 4
	for p in profile.size():
		var inset: float = profile[p].x
		var y: float = profile[p].y
		var slope := _slope(profile, p)
		for i in ring:
			var out := _direction(i)
			var at := _outline(i, size, corner, inset)
			var normal := Vector3(out.x * slope.x, slope.y, out.y * slope.x)
			var shade: float = profile[p].z
			tool.set_color(Color(shade, shade, shade))
			tool.set_normal(normal)
			tool.set_tangent(_tangent(normal))
			# The outer walls take the wood next to them instead of a smeared line of it.
			var unrolled := out * (HEIGHT - y) * 0.7 * float(slope.x > 0.0)
			tool.set_uv((at + unrolled + offset) / TEXTURE_UNITS + Vector2(0.5, 0.5))
			tool.add_vertex(Vector3(at.x, y, at.y))
	for p in profile.size() - 1:
		for i in ring:
			var a := p * ring + i
			var b := p * ring + (i + 1) % ring
			for index: int in [a, b, a + ring, b, b + ring, a + ring]:
				tool.add_index(index)
	# The middle of the floor.
	var last := (profile.size() - 1) * ring
	tool.set_color(Color.WHITE)
	tool.set_normal(Vector3.UP)
	tool.set_tangent(_tangent(Vector3.UP))
	tool.set_uv(offset / TEXTURE_UNITS + Vector2(0.5, 0.5))
	tool.add_vertex(Vector3(0.0, FLOOR, 0.0))
	for i in ring:
		for index: int in [last + i, last + (i + 1) % ring, last + ring]:
			tool.add_index(index)
	return tool.commit()


## The grain runs along x everywhere.
static func _tangent(normal: Vector3) -> Plane:
	var along := (Vector3.RIGHT - normal * normal.x).normalized()
	if along.length_squared() < 0.5:
		along = Vector3.DOWN * signf(normal.x)
	return Plane(along, 1.0)


## Inset from the outer edge, height, brightness.
static func _profile() -> Array[Vector3]:
	var points: Array[Vector3] = [Vector3(0.0, 0.0, 0.45), Vector3(0.0, 0.3, 0.9)]
	for i in 6:
		var a := PI / 2.0 * i / 5.0
		points.append(Vector3(_EDGE - cos(a) * _EDGE, HEIGHT - _EDGE + sin(a) * _EDGE, 1.0))
	for i in 6:
		var a := PI / 2.0 * i / 5.0
		points.append(Vector3(RIM - _EDGE + sin(a) * _EDGE, HEIGHT - _EDGE + cos(a) * _EDGE, 1.0))
	for i in 5:
		var a := PI / 2.0 * i / 4.0
		points.append(
			Vector3(
				RIM + _EDGE - cos(a) * _EDGE, FLOOR + _EDGE - sin(a) * _EDGE, lerpf(0.62, 0.55, a)
			)
		)
	points.append(Vector3(RIM + 0.40, FLOOR, 0.72))
	points.append(Vector3(RIM + 0.75, FLOOR, 0.90))
	points.append(Vector3(RIM + 0.98, FLOOR, 1.0))
	return points


## The profile's normal: x points outwards, y up.
static func _slope(profile: Array[Vector3], p: int) -> Vector2:
	var before := profile[maxi(p - 1, 0)]
	var after := profile[mini(p + 1, profile.size() - 1)]
	var along := Vector2(after.x - before.x, after.y - before.y)
	return Vector2(along.y, along.x).normalized()


static func _direction(i: int) -> Vector2:
	var angle := _angle(i)
	return Vector2(cos(angle), sin(angle))


static func _angle(i: int) -> float:
	@warning_ignore("integer_division")
	var quarter := i / (_CORNER_STEPS + 1)
	return PI / 2.0 * (quarter + float(i % (_CORNER_STEPS + 1)) / _CORNER_STEPS)


static func _outline(i: int, size: Vector2, corner: float, inset: float) -> Vector2:
	@warning_ignore("integer_division")
	var quarter := i / (_CORNER_STEPS + 1)
	var side: Vector2 = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)][quarter]
	var radius := maxf(corner - inset, 0.05)
	return side * (size * 0.5 - Vector2.ONE * (inset + radius)) + _direction(i) * radius
