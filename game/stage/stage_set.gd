class_name StageSet
extends Node3D
## Everything on the table that doesn't move: background, tray, dice rest, walls, light and the
## camera. Part of [DiceStage].

const TRAY_SIZE := Vector2(10.4, 7.6)
const REST_SIZE := Vector2(10.4, 2.75)
const GAP := 0.14
const _TILT := deg_to_rad(15.0)
const _FOV := 26.0
## The painted backgrounds are twice as high as wide.
const _TABLE_RATIO := 2.0

var table_material := StandardMaterial3D.new()
var wood := StandardMaterial3D.new()

var _shake := 0.0
var _sun := DirectionalLight3D.new()
var _camera := Camera3D.new()
var _camera_home := Vector2.ZERO
var _table := MeshInstance3D.new()
## The part of the screen that tray and rest fill.
var _space := Rect2()


func _init() -> void:
	_build_light()
	_build_table()
	_build_tray()


func _ready() -> void:
	# The camera's place depends on the whole screen too. It can change while the free part stays
	# where it is (Android shows or hides its bars), and then nobody calls [method fit].
	get_viewport().size_changed.connect(func() -> void: fit(_space))


func _process(delta: float) -> void:
	if _shake <= 0.0:
		return
	_shake = maxf(_shake - delta * 4.0, 0.0)
	var amount := _shake * _shake * 0.10
	_camera.h_offset = _camera_home.x + randf_range(-amount, amount)
	_camera.v_offset = _camera_home.y + randf_range(-amount, amount)


## Something heavy landed.
func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


## Moves the camera so that tray and rest fill [param rect] (viewport coordinates).
func fit(rect: Rect2) -> void:
	_space = rect
	if not is_inside_tree() or not rect.has_area():
		return
	var view := get_viewport().get_visible_rect().size
	var depth := TRAY_SIZE.y + GAP + REST_SIZE.y
	var units := Vector2(
		TRAY_SIZE.x + 0.35, depth * cos(_TILT) + TrayMesh.HEIGHT * sin(_TILT) + 0.5
	)
	var scale_px := minf(rect.size.x / units.x, rect.size.y / units.y)
	# Perspective makes the near rim wider: measure, and correct until it fits exactly.
	var center := rect.get_center()
	for i in 4:
		_aim(scale_px, center, view)
		var table := table_rect()
		scale_px *= minf(rect.size.x / table.size.x, rect.size.y / table.size.y)
		center += rect.get_center() - table.get_center()
	_aim(scale_px, center, view)
	_cover_screen_with_table(view)


## Where tray and dice rest are on the screen, rims included.
func table_rect() -> Rect2:
	var tray := rect_around(Vector3(0.0, TrayMesh.HEIGHT, 0.0), TRAY_SIZE)
	return tray.merge(rect_around(Vector3(0.0, TrayMesh.HEIGHT, rest_z()), REST_SIZE))


## Points the camera so that the middle of the table is at [param center] of the screen.
func _aim(scale_px: float, center: Vector2, view: Vector2) -> void:
	var distance := view.y / (2.0 * scale_px * tan(deg_to_rad(_FOV) * 0.5))
	var target := Vector3(0.0, TrayMesh.FLOOR, _center_z())
	_camera.position = target + Vector3(0.0, cos(_TILT), sin(_TILT)) * distance
	_camera.look_at(target, Vector3.FORWARD)
	# A tight range keeps the shadows sharp: they are drawn for exactly this part of the view.
	_camera.near = distance * 0.7
	_camera.far = distance * 1.3
	_sun.directional_shadow_max_distance = _camera.far
	var from_center := center - view * 0.5
	_camera_home = Vector2(-from_center.x, from_center.y) / scale_px
	_camera.h_offset = _camera_home.x
	_camera.v_offset = _camera_home.y


## The part of the screen that a flat rectangle around [param center] takes up.
func rect_around(center: Vector3, size: Vector2) -> Rect2:
	var rect := Rect2(_camera.unproject_position(center), Vector2.ZERO)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at := center + Vector3(corner.x * size.x, 0.0, corner.y * size.y) * 0.5
		rect = rect.expand(_camera.unproject_position(at))
	return rect


## The part of the screen that these points take up.
func rect_of(points: PackedVector3Array) -> Rect2:
	var rect := Rect2(_camera.unproject_position(points[0]), Vector2.ZERO)
	for point in points:
		rect = rect.expand(_camera.unproject_position(point))
	return rect


## The middle of the dice rest.
static func rest_z() -> float:
	return TRAY_SIZE.y * 0.5 + GAP + REST_SIZE.y * 0.5


## The middle of tray and rest together.
static func _center_z() -> float:
	return (GAP + REST_SIZE.y) * 0.5


## Scales the painted background like "cover", so that it always reaches the screen's edges.
func _cover_screen_with_table(view: Vector2) -> void:
	var seen := Rect2(_camera.position.x, _camera.position.z, 0.0, 0.0)
	for corner: Vector2 in [Vector2.ZERO, Vector2(view.x, 0), Vector2(0, view.y), view]:
		var from := _camera.project_ray_origin(corner)
		var ray := _camera.project_ray_normal(corner)
		var at := from - ray * from.y / ray.y
		seen = seen.expand(Vector2(at.x, at.z))
	seen = seen.grow(0.3)
	var width := maxf(seen.size.x, seen.size.y / _TABLE_RATIO)
	_table.scale = Vector3(width, 1.0, width * _TABLE_RATIO)
	_table.position = Vector3(seen.get_center().x, 0.0, seen.get_center().y)


func _build_light() -> void:
	# From the window at the top left.
	_sun.look_at_from_position(Vector3(-6.0, 12.0, -7.0), Vector3.ZERO)
	_sun.light_color = Color("fff3e0")
	_sun.light_energy = 1.05
	_sun.shadow_enabled = true
	_sun.shadow_opacity = 0.72
	_sun.shadow_blur = 1.0
	_sun.shadow_bias = 0.04
	_sun.shadow_normal_bias = 0.6
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(_sun)
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = preload("res://assets/textures/studio.png")
	var sky := Sky.new()
	sky.sky_material = panorama
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("dfe6ff")
	environment.ambient_light_energy = 0.42
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		# The OpenGL fallback adds the sunlight in sRGB, which makes everything brighter.
		_sun.light_energy = 0.55
		environment.ambient_light_energy = 0.2
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	_camera.fov = _FOV
	_camera.current = true
	add_child(_camera)


func _build_table() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	table_material.roughness = 1.0
	table_material.metallic_specular = 0.0
	_table.mesh = plane
	_table.material_override = table_material
	_table.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_table)


func _build_tray() -> void:
	wood.vertex_color_use_as_albedo = true
	wood.roughness = 0.5
	wood.metallic_specular = 0.35
	wood.normal_enabled = true
	wood.normal_scale = 0.7
	var middle := _center_z()
	for part: Array in [[TRAY_SIZE, 0.0], [REST_SIZE, rest_z()]]:
		var size: Vector2 = part[0]
		var z: float = part[1]
		var tray := MeshInstance3D.new()
		tray.mesh = TrayMesh.build(size, 1.15, Vector2(0.0, z - middle))
		tray.material_override = wood
		tray.position.z = z
		add_child(tray)
	_build_walls()


## Invisible walls stand on the rim, so that no die ever leaves the tray.
func _build_walls() -> void:
	var walls := StaticBody3D.new()
	walls.physics_material_override = PhysicsMaterial.new()
	walls.physics_material_override.bounce = 0.25
	walls.physics_material_override.friction = 0.6
	var inner := TRAY_SIZE * 0.5 - Vector2.ONE * TrayMesh.RIM
	_add_box(walls, Vector3(0, TrayMesh.FLOOR - 1.0, 0), Vector3(20, 2, 20))
	for side: float in [-1.0, 1.0]:
		_add_box(walls, Vector3(side * (inner.x + 1.0), 6, 0), Vector3(2, 14, 20))
		_add_box(walls, Vector3(0, 6, side * (inner.y + 1.0)), Vector3(20, 14, 2))
		for other: float in [-1.0, 1.0]:
			var corner := _add_box(
				walls,
				Vector3(side * (inner.x + 0.78), 6, other * (inner.y + 0.78)),
				Vector3(2, 14, 2)
			)
			corner.rotation.y = PI / 4.0
	add_child(walls)


func _add_box(body: StaticBody3D, at: Vector3, size: Vector3) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	body.add_child(collider)
	return collider
