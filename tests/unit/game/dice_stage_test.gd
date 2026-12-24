extends GdUnitTestSuite
## The dice: every side of the mesh is where the values say, and real throws always end with
## five flat dice in the tray.

const THROWS := 12

var _speed := 1.0


func before() -> void:
	_speed = Engine.time_scale
	Engine.time_scale = 6.0
	Engine.max_physics_steps_per_frame = 64


func after() -> void:
	Engine.time_scale = _speed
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
	var seen := {}
	for i in THROWS:
		var before_throw := Engine.get_physics_frames()
		stage.throw([0, 1, 2, 3, 4])
		var results: PackedInt32Array = await stage.settled
		var seconds := (
			float(Engine.get_physics_frames() - before_throw) / Engine.physics_ticks_per_second
		)
		longest = maxf(longest, seconds)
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
	assert_float(longest).is_less(4.0)


func test_held_dice_are_not_thrown() -> void:
	var stage: DiceStage = auto_free(DiceStage.new())
	add_child(stage)
	stage.show_values(PackedInt32Array([6, 6, 1, 2, 3]), [true, true, false, false, false])
	stage.throw([2, 3, 4])
	var results: PackedInt32Array = await stage.settled
	assert_int(results[0]).is_equal(6)
	assert_int(results[1]).is_equal(6)
	assert_vector(stage._dice[0].position).is_equal(stage.rest_place(0))
