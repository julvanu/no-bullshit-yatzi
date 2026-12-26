class_name DiceCup
extends AnimatableBody3D
## The dice cup. It collects dice, shakes them for as long as the player likes and pours them onto
## the tray. In the cup the dice are real bodies too: they rattle because its walls hit them.

## The dice are out and on their own.
signal poured

enum Phase { AWAY, GATHER, SHAKE, POUR, LEAVE }

## Only dice in the cup collide with it.
const LAYER := 2
## Even a short tap shakes this long.
const SHAKE_AT_LEAST := 0.3
const _HOP := 0.16
## The dice jump in one after the other.
const _HOP_LATER := 0.04
## From the mouth to its place in the cup.
const _DROP := 0.1
const _TIP := 0.15
const _POUR := 0.4
const _LEAVE := 0.24
## Shakes per second.
const _PACE := 3.7
const _HALF := CupMesh.HEIGHT * 0.5
## While the cup shakes, an invisible lid keeps the dice in.
const _LID := _HALF + 1.0
const _WALLS := 14

const _AWAY_AT := Vector3(10.5, 5.5, 0.0)
## Above the tray, the mouth turned towards the player's eyes but showing some of the leather.
const _HOLD_AT := Vector3(0.0, 3.7, 0.3)
const _HOLD_TURN := Vector3(-0.42, 0.0, 0.0)
const _TIP_AT := Vector3(2.2, 4.0, -0.3)

var _phase := Phase.AWAY
var _time := 0.0
var _dice: Array[Die] = []
## How many of them are already past the mouth.
var _dropped := 0
var _is_let_go := false
var _rng: RandomNumberGenerator
var _lid: CollisionShape3D
## Where the current movement began, and where the mouth points when the dice fly.
var _from := Transform3D.IDENTITY
var _tipped := Transform3D.IDENTITY


func _init() -> void:
	collision_layer = LAYER
	collision_mask = 0
	sync_to_physics = false
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.35
	physics_material_override.bounce = 0.4
	_build_walls()
	var body := MeshInstance3D.new()
	body.mesh = CupMesh.build()
	var leather := StandardMaterial3D.new()
	leather.albedo_texture = preload("res://assets/textures/cup/leather_albedo.jpg")
	leather.normal_enabled = true
	leather.normal_texture = preload("res://assets/textures/cup/leather_normal.jpg")
	leather.roughness = 0.55
	leather.metallic_specular = 0.4
	body.set_surface_override_material(0, leather)
	var lining := StandardMaterial3D.new()
	lining.albedo_color = Color("a3302f")
	lining.vertex_color_use_as_albedo = true
	lining.roughness = 1.0
	lining.metallic_specular = 0.1
	body.set_surface_override_material(1, lining)
	add_child(body)
	put_away()


func _physics_process(delta: float) -> void:
	_time += delta
	match _phase:
		Phase.GATHER:
			_gather()
		Phase.SHAKE:
			_shake()
		Phase.POUR:
			_pour()
		Phase.LEAVE:
			var gone := Transform3D(_tipped.basis, _AWAY_AT)
			transform = _from.interpolate_with(gone, ease(_time / _LEAVE, 1.8))
			if _time >= _LEAVE:
				put_away()


## Fetches [param dice] and shakes them until [method let_go].
func take(dice: Array[Die], rng: RandomNumberGenerator) -> void:
	put_away()
	_dice = dice
	_rng = rng
	_from = Transform3D(_hold().basis, _AWAY_AT)
	transform = _from
	visible = true
	_enter(Phase.GATHER)
	for i in _dice.size():
		var mouth := _hold() * _spot(i, _HALF + 0.9)
		# Every die goes in with a completely random rotation; the rattling comes on top.
		_dice[i].hop(mouth, Basis(random_rotation(rng)), _HOP + i * _HOP_LATER, 1.0)


## Pours the dice out, as soon as they were shaken at least shortly.
func let_go() -> void:
	_is_let_go = true


## Gone at once, without its dice.
func put_away() -> void:
	_release_dice()
	_dice = []
	_dropped = 0
	_is_let_go = false
	visible = false
	transform = Transform3D(Basis.IDENTITY, _AWAY_AT)
	_enter(Phase.AWAY)


## True from the first die jumping in until the cup tips over.
func is_shaking() -> bool:
	return _phase == Phase.GATHER or _phase == Phase.SHAKE


## True while the dice are its business, not the tray's.
func is_busy() -> bool:
	return is_shaking() or _phase == Phase.POUR


func has_inside(point: Vector3) -> bool:
	if not visible:
		return false
	var at := transform.affine_inverse() * point
	return Vector2(at.x, at.z).length() < CupMesh.INNER and absf(at.y) < _LID


## Points around both ends, to find out where the cup is on the screen.
func outline() -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in 12:
		var angle := TAU * i / 12.0
		for y: float in [-_HALF, _HALF]:
			points.append(transform * Vector3(cos(angle) * 2.2, y, sin(angle) * 2.2))
	return points


## Every rotation is equally likely (Shoemake).
static func random_rotation(rng: RandomNumberGenerator) -> Quaternion:
	var u := rng.randf()
	var a := rng.randf() * TAU
	var b := rng.randf() * TAU
	var s := sqrt(1.0 - u)
	var c := sqrt(u)
	return Quaternion(s * sin(a), s * cos(a), c * sin(b), c * cos(b)).normalized()


func _enter(phase: Phase) -> void:
	_phase = phase
	_time = 0.0
	_from = transform
	_lid.disabled = phase != Phase.SHAKE


func _gather() -> void:
	transform = _from.interpolate_with(_hold(), ease(minf(_time / _HOP, 1.0), 0.4))
	while _dropped < _dice.size() and _time >= _HOP + _dropped * _HOP_LATER:
		var die := _dice[_dropped]
		die.hop(_hold() * _spot(_dropped, -1.1 + _dropped * 0.95), die.basis, _DROP, 0.0)
		_dropped += 1
	if _time < _HOP + (_dice.size() - 1) * _HOP_LATER + _DROP:
		return
	for die in _dice:
		die.collision_mask |= LAYER
		die.throw(Vector3.ZERO, _random_spin(12.0))
	_enter(Phase.SHAKE)


## The dice lie left and right in turns, so that they don't get into each other's way.
static func _spot(index: int, height: float) -> Vector3:
	return Vector3(0.7 if index % 2 == 0 else -0.7, height, 0.0)


## A quick ellipse with a turn of the wrist; it gets a little wilder the longer it lasts.
func _shake() -> void:
	var swing := minf(_time / 0.12, 1.0) * lerpf(0.75, 1.0, minf(_time / 1.5, 1.0))
	var angle := _time * _PACE * TAU
	var home := _hold()
	var turn := Basis(Vector3.BACK, sin(angle + 0.7) * 0.24 * swing)
	var sway := Vector3(sin(angle) * 0.62, sin(angle * 2.0) * 0.42, sin(angle * 0.5) * 0.24) * swing
	transform = Transform3D(turn * home.basis, home.origin + sway)
	_keep_dice_in()
	if _is_let_go and _time >= SHAKE_AT_LEAST:
		_enter(Phase.POUR)
		var yaw := Basis(Vector3.UP, _rng.randf_range(-0.22, 0.22))
		_tipped = Transform3D(yaw * Basis(Vector3.BACK, 1.75), _TIP_AT)


func _pour() -> void:
	var before := _time - get_physics_process_delta_time()
	if _time < _TIP:
		transform = _from.interpolate_with(_tipped, smoothstep(0.0, _TIP, _time))
		_keep_dice_in()
		return
	if before < _TIP:
		for die in _dice:
			die.throw(_pour_velocity(die), _random_spin(20.0))
	var back := smoothstep(_TIP, _POUR, _time)
	transform = _tipped.translated(_tipped.basis.y * back * -0.8)
	for die in _dice:
		if not has_inside(die.position):
			die.collision_mask &= ~LAYER
	if _time >= _POUR:
		_release_dice()
		_enter(Phase.LEAVE)
		poured.emit()


## Out of the mouth, with some spread; those in front are faster, so that nothing gets stuck.
func _pour_velocity(die: Die) -> Vector3:
	var place := (transform.affine_inverse() * die.position).y / _HALF
	var speed := 16.5 + place * 2.5 + _rng.randf_range(-1.5, 2.5)
	var spread := Vector3(0.0, _rng.randf_range(-2.0, 2.0), _rng.randf_range(-3.5, 3.5))
	return _tipped.basis.y * speed + spread


func _random_spin(strength: float) -> Vector3:
	return random_rotation(_rng) * Vector3.UP * _rng.randf_range(0.4, 1.0) * strength


## No die ever gets lost, however wild the shaking is.
func _keep_dice_in() -> void:
	for die in _dice:
		if not has_inside(die.position):
			die.position = transform * Vector3(0.0, _HALF * 0.6, 0.0)
			die.linear_velocity = -transform.basis.y * 4.0


func _release_dice() -> void:
	for die in _dice:
		die.collision_mask &= ~LAYER


static func _hold() -> Transform3D:
	return Transform3D(Basis.from_euler(_HOLD_TURN), _HOLD_AT)


## Thick walls outside the free space, so that nothing gets through them.
func _build_walls() -> void:
	const THICK := 1.4
	var length := _HALF + _LID
	var side := 2.0 * (CupMesh.INNER + THICK) * tan(PI / _WALLS)
	for i in _WALLS:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / _WALLS)
		var wall := _add_box(
			out * (CupMesh.INNER + THICK * 0.5) + Vector3.UP * (_LID - _HALF) * 0.5,
			Vector3(THICK, length, side)
		)
		wall.rotation.y = TAU * i / _WALLS
	_add_box(Vector3.DOWN * (_HALF - 0.12 + THICK * 0.5), Vector3(5.0, THICK, 5.0))
	_lid = _add_box(Vector3.UP * (_LID + THICK * 0.5), Vector3(5.0, THICK, 5.0))


func _add_box(at: Vector3, size: Vector3) -> CollisionShape3D:
	var box := BoxShape3D.new()
	box.size = size
	var collider := CollisionShape3D.new()
	collider.shape = box
	collider.position = at
	add_child(collider)
	return collider
