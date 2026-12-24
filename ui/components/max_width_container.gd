class_name MaxWidthContainer
extends Container
## Centers its children horizontally and keeps them at most [member max_width] wide. Keeps text
## and forms readable in landscape and on tablets; in portrait it simply fills the width.

@export var max_width := 1000.0:
	set(value):
		max_width = value
		queue_sort()


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		var width := minf(size.x, max_width)
		var rect := Rect2((size.x - width) / 2.0, 0.0, width, size.y)
		for child in get_children():
			var control := child as Control
			if control != null and control.visible:
				fit_child_in_rect(control, rect)


func _get_minimum_size() -> Vector2:
	var result := Vector2.ZERO
	for child in get_children():
		var control := child as Control
		if control != null and control.visible:
			var child_min := control.get_combined_minimum_size()
			result.x = maxf(result.x, minf(child_min.x, max_width))
			result.y = maxf(result.y, child_min.y)
	return result
