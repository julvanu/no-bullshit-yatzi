class_name DiceStage
extends Node3D
## The table: background, tray, dice rest, dice cup and five dice, with light and camera. Throws
## are real physics; nothing decides the result beforehand.
## [br]Screens put it behind their controls and call [method fit] with the part of the screen the
## tray should fill.

## All thrown dice lie still; the values of all five dice.
signal settled(values: PackedInt32Array)
## A die hit something; [param strength] 0 to 1.
signal knocked(strength: float, surface: Surface)

enum Surface { WOOD, DIE, CUP }

const DICE := 5
## Seconds after which a throw ends in any case.
const TIMEOUT := 5.0
const _DIE_Y := TrayMesh.FLOOR + DieMesh.SIZE * 0.5
const _FLAT := 0.985
## Seconds a die has to lie still to count.
const _CALM := 0.08
## Seconds in the air of a die that has to move away.
const _JUMP := 0.24
## Nobody wants to wait for dice: after this many seconds they lose their swing.
const _TIRED_AFTER := 0.45

## Injected in tests to throw the same way again.
var rng := RandomNumberGenerator.new()

var _dice: Array[Die] = []
var _thrown: Array[int] = []
var _is_throwing := false
## The dice have left the cup and nobody touches them.
var _is_rolling_out := false
var _throw_time := 0.0
## How long each die has been lying still.
var _still := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _set := StageSet.new()
var _cup := DiceCup.new()
var _dice_material := ORMMaterial3D.new()
## Where each die lay before it went to the rest.
var _lay_at: Array[Transform3D] = []


func _init() -> void:
	rng.randomize()
	add_child(_set)
	add_child(_cup)
	_cup.poured.connect(_on_poured)
	_dice_material.normal_enabled = true
	_dice_material.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
	_dice_material.emission = Color.BLACK
	for i in DICE:
		var die := Die.new()
		die.set_material(_dice_material)
		die.hit.connect(_on_die_hit)
		add_child(die)
		_dice.append(die)
		_lay_at.append(Transform3D.IDENTITY)
	show_values(PackedInt32Array([1, 2, 3, 4, 5]), [])


func _physics_process(delta: float) -> void:
	if _is_rolling_out:
		_watch_throw(delta)


## Dresses the stage in the skins the player uses.
func apply(profile: Profile) -> void:
	for kind: Cosmetic.Kind in Cosmetic.Kind.values():
		apply_skin(profile.equipped(kind))


func apply_skin(item: Cosmetic) -> void:
	var albedo := load(item.texture_path()) as Texture2D
	match item.kind:
		Cosmetic.Kind.TABLE:
			_set.table_material.albedo_texture = albedo
		Cosmetic.Kind.BOARD:
			_set.wood.albedo_texture = albedo
			_set.wood.normal_texture = load(item.texture_path("normal")) as Texture2D
		Cosmetic.Kind.DICE:
			_dice_material.albedo_texture = albedo
			_dice_material.normal_texture = load(item.texture_path("normal")) as Texture2D
			_dice_material.orm_texture = load(item.texture_path("orm")) as Texture2D
			_dice_material.emission_enabled = item.glow > 0.0
			_dice_material.emission_texture = (
				load(item.texture_path("emission")) as Texture2D if item.glow > 0.0 else null
			)
			_dice_material.emission_energy_multiplier = item.glow


## Moves the camera so that tray and rest fill [param rect] (viewport coordinates).
func fit(rect: Rect2) -> void:
	_set.fit(rect)


## Collects the dice with these indices in the cup and shakes them until [method let_go].
func shake(indices: Array[int]) -> void:
	_thrown = indices.duplicate()
	_is_throwing = true
	_is_rolling_out = false
	var dice: Array[Die] = []
	for index in _thrown:
		dice.append(_dice[index])
	_cup.take(dice, rng)


## Pours the dice out of the cup; [signal settled] follows.
func let_go() -> void:
	_cup.let_go()


## One short shake and out.
func throw(indices: Array[int]) -> void:
	shake(indices)
	let_go()


func is_shaking() -> bool:
	return _cup.is_shaking()


func is_in_cup(index: int) -> bool:
	return _cup.has_inside(_dice[index].position)


## Where the cup is on the screen; empty while there is none.
func cup_rect() -> Rect2:
	return _set.rect_of(_cup.outline()) if _cup.visible else Rect2()


## True from taking the dice until they lie still.
func is_throwing() -> bool:
	return _is_throwing


func values() -> PackedInt32Array:
	var all := PackedInt32Array()
	for die in _dice:
		all.append(die.value())
	return all


## Lays the dice out without a throw (a loaded game, the menu). [param held]: which of them are
## in the rest; may be empty.
func show_values(dice_values: PackedInt32Array, held: Array[bool]) -> void:
	_cup.put_away()
	_is_throwing = false
	_is_rolling_out = false
	var places: Array[Vector2] = [
		Vector2(-2.9, -1.5),
		Vector2(2.6, -1.7),
		Vector2(0.1, 0.1),
		Vector2(-2.6, 1.6),
		Vector2(2.9, 1.4)
	]
	var turns: Array[float] = [0.35, -0.5, 0.12, -0.2, 0.62]
	for i in DICE:
		var turned := DieMesh.basis_for(maxi(dice_values[i], 1), turns[i])
		var at := Vector3(places[i].x, _DIE_Y, places[i].y)
		_lay_at[i] = Transform3D(turned, at)
		if held.size() > i and held[i]:
			_dice[i].place(rest_place(i), DieMesh.basis_for(dice_values[i]))
		else:
			_dice[i].place(at, turned)


## Puts a die into the rest, or back onto the tray.
func set_held(index: int, is_held: bool) -> void:
	var die := _dice[index]
	if is_held:
		_lay_at[index] = die.transform
		die.hop(rest_place(index), DieMesh.basis_for(die.value()))
	else:
		die.hop(_free_spot(index, _lay_at[index].origin), _lay_at[index].basis)


## The middle of a die's place in the rest.
func rest_place(index: int) -> Vector3:
	var x := (index - (DICE - 1) * 0.5) * (DieMesh.SIZE + 0.28)
	return Vector3(x, _DIE_Y, StageSet.rest_z())


## The die at a point of the screen, or -1. Generous, for fingers.
func die_at(screen: Vector2) -> int:
	var best := -1
	var best_distance := INF
	for i in DICE:
		var rect := die_rect(i)
		var distance := rect.get_center().distance_to(screen)
		if distance < rect.size.x * 0.85 and distance < best_distance:
			best = i
			best_distance = distance
	return best


## Where a die is on the screen.
func die_rect(index: int) -> Rect2:
	return _set.rect_around(_dice[index].position, Vector2(DieMesh.SIZE, DieMesh.SIZE))


## Where the tray (without the rest) is on the screen.
func tray_rect() -> Rect2:
	return _set.rect_around(Vector3(0.0, TrayMesh.HEIGHT, 0.0), StageSet.TRAY_SIZE)


## Where tray and dice rest are on the screen, rims included.
func table_rect() -> Rect2:
	return _set.table_rect()


## The dice jump for joy.
func cheer(indices: Array[int]) -> void:
	for i in indices.size():
		var die := _dice[indices[i]]
		var spot := die.position
		var turned := die.basis
		var tween := create_tween()
		tween.tween_interval(0.07 * i)
		tween.tween_callback(func() -> void: die.hop(spot, turned, 0.42, 1.8))


func _on_poured() -> void:
	_is_rolling_out = true
	_throw_time = 0.0
	_still.fill(0.0)


func _watch_throw(delta: float) -> void:
	_throw_time += delta
	var calm := true
	if _throw_time >= _TIRED_AFTER and _throw_time - delta < _TIRED_AFTER:
		for index in _thrown:
			_dice[index].tire(true)
	for index in _thrown:
		var die := _dice[index]
		var is_leaning := _is_leaning(index)
		# What leans creeps for a while before it stays: no need to wait for that.
		var is_still := die.is_resting() or (is_leaning and die.is_slow())
		_still[index] = _still[index] + delta if is_still else 0.0
		if _still[index] < _CALM:
			calm = false
		elif is_leaning and _throw_time < TIMEOUT:
			calm = false
			_still[index] = 0.0
			_push(index)
	if not calm and _throw_time < TIMEOUT:
		return
	_is_throwing = false
	_is_rolling_out = false
	for index in _thrown:
		var die := _dice[index]
		die.settle()
		die.position.y = _DIE_Y
		_lay_at[index] = die.transform
	settled.emit(values())


func _is_leaning(index: int) -> bool:
	var die := _dice[index]
	return DieMesh.flatness(die.basis) < _FLAT or absf(die.position.y - _DIE_Y) > 0.12


## A die that leans on something or lies on another jumps, spinning, to where there is room.
func _push(index: int) -> void:
	var die := _dice[index]
	var wish := Vector3(die.position.x, _DIE_Y, die.position.z)
	var way := (_free_spot(index, wish) - die.position) / _JUMP
	way.y += 0.5 * _gravity * _JUMP
	die.linear_velocity = way
	die.angular_velocity = DiceCup.random_rotation(rng) * Vector3.UP * rng.randf_range(6.0, 12.0)


## [param wish], or the nearest place to it that is free.
func _free_spot(index: int, wish: Vector3) -> Vector3:
	var limit := StageSet.TRAY_SIZE * 0.5 - Vector2.ONE * (TrayMesh.RIM + DieMesh.SIZE * 0.75)
	for ring in 12:
		for step in 12:
			var angle := TAU * step / 12.0
			var at := wish + Vector3(cos(angle), 0.0, sin(angle)) * ring * 0.45
			at.x = clampf(at.x, -limit.x, limit.x)
			at.z = clampf(at.z, -limit.y, limit.y)
			if _is_free(at, index):
				return at
	return wish


func _is_free(at: Vector3, index: int) -> bool:
	for i in DICE:
		if i != index and _dice[i].position.distance_to(at) < DieMesh.SIZE * 1.3:
			return false
	return true


func _on_die_hit(speed: float, other: Node) -> void:
	var strength := clampf(speed / 20.0, 0.0, 1.0)
	if _cup.is_busy():
		# Dice and cup fly together: their speed says little about how hard they knock.
		strength = rng.randf_range(0.25, 0.6)
	else:
		_set.shake(strength * 0.8)
	var surface := Surface.WOOD
	if other is Die:
		surface = Surface.DIE
	elif other is DiceCup:
		surface = Surface.CUP
	knocked.emit(strength, surface)
