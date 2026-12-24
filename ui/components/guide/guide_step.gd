class_name GuideStep
extends RefCounted
## One step of an in-game guide: a short text (translation key) and what it points at, either a
## control or a rectangle computed every frame (for things that move, such as the player).
## [br]If the text tells the player to do something, make the step a task: then they can do it right
## where the step points, and the guide goes on by itself:
## [codeblock]
## GuideStep.make("GUIDE_NEXT", shop_button).task(shop_button.pressed)
## [/codeblock]

var text_key: String
## The control to highlight, or null.
var node: Control
## Returns the rectangle to highlight in global canvas coordinates (used when [member node] is
## null). Empty: nothing is highlighted and the text sits in the middle.
var rect_source: Callable

## Emitted when the player has done what the step asks for (any of them).
var _done: Array[Signal] = []
var _practice := Callable()
var _anywhere := false
var _at_bottom := false
## What is connected to each signal of [member _done] while the task is running.
var _listeners: Array[Callable] = []


## A step that points at [param target]: a [Control], a [Rect2], a [Callable] returning a Rect2,
## or null for none.
static func make(text: String, target: Variant = null) -> GuideStep:
	var step := GuideStep.new()
	step.text_key = text
	if target is Control:
		step.node = target as Control
	elif target is Rect2:
		var fixed := target as Rect2
		step.rect_source = func() -> Rect2: return fixed
	elif target is Callable:
		step.rect_source = target as Callable
	return step


## Makes this step a task that is done when [param done] is emitted (call it again to add another
## signal). Touches inside the highlighted rectangle then reach what lies below, and what the guide
## stops is running meanwhile. If more than the task would be possible there, pass
## [param practice]: it is called with true when the step starts and with false when it ends, and
## the game holds back everything else in between (enemies, other controls).
func task(done: Signal, practice := Callable()) -> GuideStep:
	_done.append(done)
	if practice.is_valid():
		_practice = practice
	return self


## The task can be done anywhere on the screen, not only where the step points ("drag anywhere to
## fly"). Use it with a practice function, because every control can be reached.
func anywhere() -> GuideStep:
	_anywhere = true
	return self


## The card goes to the bottom of the screen instead of next to the target: for steps during which
## the player has to see what is around it.
func at_bottom() -> GuideStep:
	_at_bottom = true
	return self


func is_at_bottom() -> bool:
	return _at_bottom


func is_task() -> bool:
	return not _done.is_empty()


## Whether a touch at [param point] reaches the game; [param window] is what the guide leaves
## open around the target (empty: nothing).
func lets_through(point: Vector2, window: Rect2) -> bool:
	return is_task() and (_anywhere or window.has_point(point))


## Starts the task: [param on_done] is called when it is done, until [method stop].
func start(on_done: Callable) -> void:
	if not is_task():
		return
	for done in _done:
		var count := _argument_count(done)
		_listeners.append(on_done.unbind(count) if count > 0 else on_done)
		done.connect(_listeners[-1])
	if _practice.is_valid():
		_practice.call(true)


func stop() -> void:
	if _listeners.is_empty():
		return
	for i in _done.size():
		if is_instance_valid(_done[i].get_object()):
			_done[i].disconnect(_listeners[i])
	_listeners.clear()
	if _practice.is_valid():
		_practice.call(false)


func _argument_count(done: Signal) -> int:
	for info in done.get_object().get_signal_list():
		if info["name"] == done.get_name():
			return (info["args"] as Array).size()
	return 0


## The rectangle to highlight in global canvas coordinates; empty for none.
func target_rect() -> Rect2:
	if node != null:
		return node.get_global_rect() if node.is_visible_in_tree() else Rect2()
	if rect_source.is_valid():
		return rect_source.call() as Rect2
	return Rect2()
