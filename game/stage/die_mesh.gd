class_name DieMesh
extends RefCounted
## Builds the die: a cube with rounded edges whose six faces use the 3x2 atlas painted by
## tools/art/make_dice.py. Also knows which value lies on which side.

## Edge length in world units.
const SIZE := 1.5
## Radius of the rounded edges, as a part of half the edge length.
const ROUNDING := 0.26
const _ARC_STEPS := 5
## Directions in which the physics shape touches a rounded corner.
const _ROUND: Array[Vector3] = [
	Vector3(1, 0, 0),
	Vector3(0, 1, 0),
	Vector3(0, 0, 1),
	Vector3(1, 1, 0),
	Vector3(1, 0, 1),
	Vector3(0, 1, 1),
	Vector3(1, 1, 1),
]

## Per value: normal, right and up axis of its face. The same table as in make_dice.py.
const FACES: Dictionary[int, Array] = {
	1: [Vector3.UP, Vector3.RIGHT, Vector3.FORWARD],
	2: [Vector3.RIGHT, Vector3.FORWARD, Vector3.UP],
	3: [Vector3.BACK, Vector3.RIGHT, Vector3.UP],
	4: [Vector3.FORWARD, Vector3.LEFT, Vector3.UP],
	5: [Vector3.LEFT, Vector3.BACK, Vector3.UP],
	6: [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
}

static var _mesh: ArrayMesh
static var _shape: ConvexPolygonShape3D


static func mesh() -> ArrayMesh:
	if _mesh == null:
		_mesh = _build()
	return _mesh


## A cube with rounded edges like the mesh: it tumbles over them like a real die. Edges that are
## simply cut off would be small flat sides on which a die sometimes stays.
static func shape() -> ConvexPolygonShape3D:
	if _shape == null:
		var inner := 1.0 - ROUNDING
		var points := PackedVector3Array()
		for x: float in [-1.0, 1.0]:
			for y: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					var corner := Vector3(x, y, z)
					for part: Vector3 in _ROUND:
						var out := (corner * part).normalized() * ROUNDING
						points.append((corner * inner + out) * SIZE * 0.5)
		_shape = ConvexPolygonShape3D.new()
		_shape.points = points
	return _shape


static func normal_of(value: int) -> Vector3:
	return FACES[value][0]


## The value that lies on top when a die has the rotation [param basis].
static func value_up(basis: Basis) -> int:
	var best := 1
	for value in FACES:
		if (basis * normal_of(value)).y > (basis * normal_of(best)).y:
			best = value
	return best


## How exactly the top face points up: 1.0 is flat on the table.
static func flatness(basis: Basis) -> float:
	return (basis * normal_of(value_up(basis))).y


## A rotation with [param value] on top, turned by [param yaw]. At yaw 0 the pips stand upright
## for the player.
static func basis_for(value: int, yaw := 0.0) -> Basis:
	var normal: Vector3 = FACES[value][0]
	var right: Vector3 = FACES[value][1]
	var up: Vector3 = FACES[value][2]
	# Rotate the face's axes onto the table's: right, away from the player, up.
	var face := Basis(right, normal, -up)
	return Basis(Vector3.UP, yaw) * face.inverse()


## The nearest rotation that lies flat, keeping the value and the direction it points in.
static func flattened(basis: Basis) -> Basis:
	var normal := basis * normal_of(value_up(basis))
	var axis := normal.cross(Vector3.UP)
	if axis.length() < 0.0001:
		return basis.orthonormalized()
	return Basis(axis.normalized(), normal.angle_to(Vector3.UP)) * basis.orthonormalized()


static func _build() -> ArrayMesh:
	var lines := PackedFloat32Array()
	var inner := 1.0 - ROUNDING
	for i in range(_ARC_STEPS, -1, -1):
		lines.append(-inner - ROUNDING * tan(PI / 4.0 * i / _ARC_STEPS))
	for i in range(_ARC_STEPS + 1):
		lines.append(inner + ROUNDING * tan(PI / 4.0 * i / _ARC_STEPS))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := lines.size()
	var limit := Vector3.ONE * inner
	for value in FACES:
		var face := FACES[value]
		var normal: Vector3 = face[0]
		var right: Vector3 = face[1]
		var up: Vector3 = face[2]
		@warning_ignore("integer_division")
		var cell := Vector2((value - 1) % 3, (value - 1) / 3)
		var first := (value - 1) * count * count
		for row in count:
			for column in count:
				var at := normal + right * lines[column] + up * lines[row]
				var core := at.clamp(-limit, limit)
				var out := (at - core).normalized()
				var uv := Vector2(lines[column], -lines[row]) * 0.5 + Vector2(0.5, 0.5)
				tool.set_normal(out)
				tool.set_uv(
					(cell + uv.clamp(Vector2.ONE * 0.003, Vector2.ONE * 0.997)) / Vector2(3, 2)
				)
				tool.add_vertex((core + out * ROUNDING) * SIZE * 0.5)
		for row in count - 1:
			for column in count - 1:
				var a := first + row * count + column
				for index: int in [a, a + count, a + 1, a + 1, a + count, a + count + 1]:
					tool.add_index(index)
	tool.generate_tangents()
	return tool.commit()
