extends GdUnitTestSuite

var _screen: LoadingScreen


func before_test() -> void:
	var packed := load("res://ui/screens/loading/loading_screen.tscn") as PackedScene
	_screen = auto_free(packed.instantiate() as LoadingScreen)
	add_child(_screen)


func test_progress_never_goes_backwards() -> void:
	_screen.set_progress(0.6)
	_screen.set_progress(0.3)
	assert_float(_screen.get_progress()).is_equal(0.6)


func test_progress_is_clamped_to_one() -> void:
	_screen.set_progress(4.0)
	assert_float(_screen.get_progress()).is_equal(1.0)


func test_bar_catches_up_with_progress() -> void:
	_screen.set_progress(1.0)
	await await_millis(500)
	var bar := _screen.get_node("%ProgressBar") as ProgressBar
	assert_float(bar.value).is_greater(0.9)
