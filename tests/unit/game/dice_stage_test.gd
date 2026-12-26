extends GdUnitTestSuite
## The dice: every side of the mesh is where the values say, and real throws always end with
## five flat dice in the tray.

const THROWS := 12
## Six times as fast as the game, but with the same physics steps.
const SPEED := 6

var _speed := 1.0
var _ticks := 120


func before() -> void:
	_speed = Engine.time_scale
	_ticks = Engine.physics_ticks_per_second
	Engine.time_scale = SPEED
	Engine.physics_ticks_per_second = _ticks * SPEED
	Engine.max_physics_steps_per_frame = 64


func after() -> void:
	Engine.time_scale = _speed
	Engine.physics_ticks_per_second = _ticks
	Engine.max_physics_steps_per_frame = 8


func test_opposite_sides_add_up_to_seven() -> void:
	for value in range(1, 7):
		assert_vector(DieMesh.normal_of(value)).is_equal(-DieMesh.normal_of(7 - value))


func test_basis_for_a_value_shows_that_value() -> void:
	for value in range(1, 7):
		for yaw: float in [0.0, 1.0, 4.0]:
			var turned := DieMesh.basis_for(value, yaw)
			assert_int(DieMesh.value_up(turned)).is_equal(value)
			assert_float(turned.determinant()).is_equal_approx(1.0, 0.001)
			assert_float(DieMesh.flatness(turned)).is_equal_approx(1.0, 0.001)


func test_flattening_keeps_the_value() -> void:
	var tilted := Basis(Vector3(1, 0, 1).normalized(), 0.3) * DieMesh.basis_for(5, 0.7)
	assert_int(DieMesh.value_up(tilted)).is_equal(5)
	var flat := DieMesh.flattened(tilted)
	assert_int(DieMesh.value_up(flat)).is_equal(5)
	assert_float(DieMesh.flatness(flat)).is_equal_approx(1.0, 0.0001)


func test_every_throw_ends_flat_inside_the_tray() -> void:
	var stage: DiceStage = auto_free(DiceStage.new())
	stage.rng.seed = 7
	add_child(stage)
	var longest := 0.0
	var sum := 0.0
	var seen := {}
	for i in THROWS:
		var before_throw := Engine.get_physics_frames()
		stage.throw([0, 1, 2, 3, 4])
		var results: PackedInt32Array = await stage.settled
		var seconds := float(Engine.get_physics_frames() - before_throw) / _ticks
		longest = maxf(longest, seconds)
		sum += seconds
		assert_array(results).has_size(5)
		assert_array(results).is_equal(stage.values())
		for value in results:
			seen[value] = true
		for index in 5:
			var die := stage._dice[index]
			assert_float(DieMesh.flatness(die.basis)).is_equal_approx(1.0, 0.001)
			assert_float(absf(die.position.x)).is_less(StageSet.TRAY_SIZE.x * 0.5)
			assert_float(absf(die.position.z)).is_less(StageSet.TRAY_SIZE.y * 0.5)
			for other in index:
				var gap := die.position.distance_to(stage._dice[other].position)
				assert_float(gap).is_greater(DieMesh.SIZE * 0.9)
	assert_int(seen.size()).is_equal(6)
	# Nobody wants to wait for dice.
	assert_float(longest).is_less(5.0)
	assert_float(sum / THROWS).is_less(3.2)


func test_held_dice_are_not_thrown() -> void:
	var stage: DiceStage = auto_free(DiceStage.new())
	add_child(stage)
	stage.show_values(PackedInt32Array([6, 6, 1, 2, 3]), [true, true, false, false, false])
	stage.throw([2, 3, 4])
	var results: PackedInt32Array = await stage.settled
	assert_int(results[0]).is_equal(6)
	assert_int(results[1]).is_equal(6)
	assert_vector(stage._dice[0].position).is_equal(stage.rest_place(0))


func _seconds(seconds: float) -> void:
	for i in int(seconds * _ticks):
		await get_tree().physics_frame


func test_the_cup_shakes_the_dice_until_it_is_let_go() -> void:
	var stage: DiceStage = auto_free(DiceStage.new())
	stage.rng.seed = 3
	add_child(stage)
	var results: Array[PackedInt32Array] = []
	stage.settled.connect(func(values: PackedInt32Array) -> void: results.append(values))
	stage.show_values(PackedInt32Array([6, 6, 1, 2, 3]), [true, false, false, false, false])
	stage.shake([1, 2, 3, 4])
	await _seconds(1.0)
	var moved := 0.0
	for i in 60:
		var before_step := stage._dice[2].position
		await _seconds(0.03)
		moved += stage._dice[2].position.distance_to(before_step)
		assert_bool(stage.is_shaking()).is_true()
		for index in 5:
			(
				assert_bool(stage.is_in_cup(index))
				. override_failure_message("die %d at step %d" % [index, i])
				. is_equal(index > 0)
			)
	# The dice rattle around instead of lying still, and nothing is decided yet.
	assert_float(moved).is_greater(6.0)
	assert_array(results).is_empty()
	stage.let_go()
	await _seconds(4.0)
	assert_array(results).has_size(1)
	assert_bool(stage.is_throwing()).is_false()
	assert_bool(stage.cup_rect().has_area()).is_false()
	for index in range(1, 5):
		assert_float(absf(stage._dice[index].position.x)).is_less(StageSet.TRAY_SIZE.x * 0.5)
		assert_float(absf(stage._dice[index].position.z)).is_less(StageSet.TRAY_SIZE.y * 0.5)


func test_a_tap_shakes_the_cup_only_shortly() -> void:
	var stage: DiceStage = auto_free(DiceStage.new())
	stage.rng.seed = 5
	add_child(stage)
	stage.shake([0, 1, 2, 3, 4])
	stage.let_go()
	assert_bool(stage.is_shaking()).is_true()
	await _seconds(0.45)
	for index in 5:
		assert_bool(stage.is_in_cup(index)).is_true()
	await _seconds(0.95)
	assert_bool(stage.is_shaking()).is_false()
	for index in 5:
		assert_bool(stage.is_in_cup(index)).is_false()


## Starting again in any phase of a throw brings exactly one result.
func test_a_throw_can_start_over_at_any_time() -> void:
	var stage: DiceStage = auto_free(DiceStage.new())
	stage.rng.seed = 11
	add_child(stage)
	for pause: float in [0.1, 0.4, 0.7, 0.85, 1.1]:
		stage.throw([0, 1, 2, 3, 4])
		await _seconds(pause)
		var count: Array[int] = [0]
		var counter := func(_values: PackedInt32Array) -> void: count[0] += 1
		stage.settled.connect(counter)
		stage.throw([0, 1, 2, 3, 4])
		await _seconds(4.5)
		stage.settled.disconnect(counter)
		assert_int(count[0]).is_equal(1)
