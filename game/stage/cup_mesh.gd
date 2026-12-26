class_name CupMesh
extends RefCounted
## Builds the dice cup: one cross-section turned around the y axis. Surface 0 is the leather
## outside with its rolled rim, surface 1 the lining. The origin is the middle of the cup.

const HEIGHT := 4.4
## Free radius inside, the same from top to bottom for the physics.
const INNER := 1.82
const _SEGMENTS := 48
const _RIM := Vector2(2.03, HEIGHT * 0.5 - 0.1)
const _RIM_RADIUS := 0.15


static func build() -> ArrayMesh:
	var half := HEIGHT * 0.5
	var outside: Array[Vector2] = [
		Vector2(0.0, -half),
		Vector2(1.78, -half),
		Vector2(1.88, -half + 0.04),
		Vector2(1.93, -half + 0.14),
		Vector2(1.95, -half * 0.5),
		Vector2(1.99, 0.0),
		Vector2(2.04, half * 0.5),
		Vector2(2.08, _RIM.y - 0.14),
	]
	for i in 9:
		var angle := lerpf(-0.6, PI + 0.4, i / 8.0)
		outside.append(_RIM + Vector2(cos(angle), sin(angle)) * _RIM_RADIUS)
	var inside: Array[Vector2] = [
		outside[-1],
		Vector2(1.87, half * 0.6),
		Vector2(1.85, 0.0),
		Vector2(INNER, -half * 0.7),
		Vector2(INNER, -half + 0.35),
		Vector2(1.7, -half + 0.16),
		Vector2(1.5, -half + 0.12),
		Vector2(0.0, -half + 0.12),
	]
	return _turn(inside, _turn(outside, ArrayMesh.new()))


## Adds the surface that [param line] draws when it turns around the axis.
static func _turn(line: Array[Vector2], mesh: ArrayMesh) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in line.size():
		var along := line[mini(p + 1, line.size() - 1)] - line[maxi(p - 1, 0)]
		var slope := Vector2(along.y, -along.x).normalized()
		for i in _SEGMENTS + 1:
			var angle := TAU * i / _SEGMENTS
			var out := Vector3(cos(angle), 0.0, sin(angle))
			tool.set_normal(out * slope.x + Vector3.UP * slope.y)
			tool.set_uv(Vector2(float(i) / _SEGMENTS, 0.5 - line[p].y / HEIGHT))
			# Less light gets down into the cup.
			var shade := clampf(0.75 + line[p].y / HEIGHT, 0.3, 1.0)
			tool.set_color(Color(shade, shade, shade))
			tool.add_vertex(out * line[p].x + Vector3.UP * line[p].y)
	var ring := _SEGMENTS + 1
	for p in line.size() - 1:
		for i in _SEGMENTS:
			var a := p * ring + i
			for index: int in [a, a + 1, a + ring, a + 1, a + ring + 1, a + ring]:
				tool.add_index(index)
	tool.generate_tangents()
	return tool.commit(mesh)
