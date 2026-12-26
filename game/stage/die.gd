class_name Die
extends RigidBody3D
## One die: thrown by the physics engine, or frozen and moved by a tween. Whatever lies on top
## after a throw is its value.

## Hit something; [param speed] in units per second.
signal hit(speed: float, other: Node)

const _MIN_HIT_SPEED := 1.2
## A die may hum on the floor: not more often than this.
const _HIT_PAUSE_MSEC := 45

var _tween: Tween
var _last_hit := 0
var _speed := 0.0


func _init() -> void:
	mass = 1.0
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 3
	tire(false)
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.55
	physics_material_override.bounce = 0.34
	var collider := CollisionShape3D.new()
	collider.shape = DieMesh.shape()
	add_child(collider)
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = DieMesh.mesh()
	add_child(body)
	body_entered.connect(_on_body_entered)


func _physics_process(_delta: float) -> void:
	if not freeze:
		_speed = maxf(linear_velocity.length(), _speed * 0.8)


func set_material(material: Material) -> void:
	(get_node(^"Body") as MeshInstance3D).material_override = material


func value() -> int:
	return DieMesh.value_up(basis)


## Lets go of the die. A completely random rotation makes every side equally likely.
func throw(velocity: Vector3, spin: Vector3) -> void:
	_stop_tween()
	tire(false)
	freeze = false
	linear_velocity = velocity
	angular_velocity = spin


## A rolling die loses its swing; a tired one comes to rest soon.
func tire(is_tired: bool) -> void:
	angular_damp = 2.6 if is_tired else 0.6
	linear_damp = 1.2 if is_tired else 0.15


func is_resting() -> bool:
	return linear_velocity.length_squared() < 0.02 and angular_velocity.length_squared() < 0.02


func is_slow() -> bool:
	return linear_velocity.length_squared() < 1.0 and angular_velocity.length_squared() < 1.0


## Stops the die exactly where it lies.
func settle() -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze = true
	basis = DieMesh.flattened(basis)


## Hops to a place; [param height] is the top of the arc. Returns the tween.
func hop(to: Vector3, turned: Basis, seconds := 0.32, height := 1.6) -> Tween:
	_stop_tween()
	freeze = true
	var from := position
	var start := basis.get_rotation_quaternion()
	var end := turned.get_rotation_quaternion()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var step := func(t: float) -> void:
		position = from.lerp(to, t) + Vector3.UP * height * 4.0 * t * (1.0 - t)
		basis = Basis(start.slerp(end, t))
	_tween.tween_method(step, 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_IN_OUT
	)
	return _tween


## Puts the die down without any movement.
func place(at: Vector3, turned: Basis) -> void:
	_stop_tween()
	freeze = true
	position = at
	basis = turned


func _stop_tween() -> void:
	if _tween != null:
		_tween.kill()


func _on_body_entered(other: Node) -> void:
	var now := Time.get_ticks_msec()
	if freeze or _speed < _MIN_HIT_SPEED or now - _last_hit < _HIT_PAUSE_MSEC:
		return
	_last_hit = now
	hit.emit(_speed, other)
