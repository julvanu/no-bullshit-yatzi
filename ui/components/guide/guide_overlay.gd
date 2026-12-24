class_name GuideOverlay
extends Control
## Shows in-game guides (docs/adr/0003-in-game-guides.md): the screen dims except for what a step
## points at ([GuideSpotlight]), and a card shows the step's text with "Skip" and "Next"
## ([GuideCard]). Each guide is shown once ([GuideBook]); skipping ends it and counts as seen.
## A guide offered while another is showing waits for it. A guide may stop a node (the game or a
## level) while it is showing: that node's processing is switched off and restored afterwards.
## A step that asks the player to do something ([method GuideStep.task]) lets exactly that through
## and goes on once it is done; everything else on the screen stays blocked.
## [br]A game uses [member GameRoot.guides]; elsewhere (a menu) add one on top of the screen:
## [codeblock]
## var steps: Array[GuideStep] = [GuideStep.make("MENU_PLAY", %PlayButton)]
## guides.offer(&"menu", steps)
## [/codeblock]

## A guide ended: [param skipped] if the player skipped it.
signal guide_closed(id: StringName, skipped: bool)

## Distance between the card and what it points at (room for the arrow).
const GAP := 70.0
## Smallest distance of the card from the screen's sides, and from its top and bottom.
const MARGIN := Vector2(40.0, 60.0)

var book := GuideBook.new()
## Switch off to never show guides (previews).
var enabled := true

var _current: Request
var _step := 0
var _queue: Array[Request] = []
var _spotlight := GuideSpotlight.new()
var _card := GuideCard.new()
## What had the keyboard or gamepad focus before the guides.
var _focus_before: Control
## A finger that started the task may leave the highlighted rectangle.
var _holds_touch := false


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	add_child(_spotlight)
	_card.name = "Card"
	_card.next_requested.connect(next)
	_card.skip_requested.connect(skip)
	add_child(_card)


func _ready() -> void:
	set_process(is_showing())
	if book.settings == null:
		book.settings = get_node_or_null(^"/root/Settings") as SettingsService


func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch == null or not is_showing():
		return
	var at := (make_input_local(touch) as InputEventScreenTouch).position
	if touch.pressed:
		_holds_touch = _lets_through(at) and not _card.get_rect().has_point(at)
	elif touch.index == 0:
		_let_go.call_deferred()
	# While the finger is down, the card must not get in its way.
	_card.mouse_behavior_recursive = (
		MOUSE_BEHAVIOR_DISABLED if _holds_touch else MOUSE_BEHAVIOR_INHERITED
	)


## Touches of a task go to what lies below.
func _has_point(point: Vector2) -> bool:
	return not (_holds_touch or _lets_through(point))


func _process(delta: float) -> void:
	if _current.is_orphaned():
		# What it covers was closed: end it without marking it seen.
		_end_current()
		_start_next()
		return
	_layout()
	_spotlight.advance(delta)


## Shows guide [param id] unless it was seen (or is already showing or waiting). [param pause]
## stops processing while it is shown. Returns true if it is shown now or later.
func offer(id: StringName, steps: Array[GuideStep], pause: Node = null) -> bool:
	if not enabled or steps.is_empty() or book.is_seen(id) or current_id() == id:
		return false
	for waiting in _queue:
		if waiting.id == id:
			return false
	_queue.append(Request.new(id, steps, pause))
	if not is_showing():
		_start_next()
	return true


func is_showing() -> bool:
	return _current != null


## The guide that is showing, or an empty name.
func current_id() -> StringName:
	return _current.id if _current != null else &""


## Where the card is (global canvas coordinates).
func card_rect() -> Rect2:
	return _card.get_global_rect()


func current_step() -> int:
	return _step


## Next step; after the last one the guide is done.
func next() -> void:
	if not is_showing():
		return
	if _step + 1 < _current.steps.size():
		_show_step(_step + 1)
	else:
		_close(false)


## Ends the current guide; it counts as seen.
func skip() -> void:
	if is_showing():
		_close(true)


func _start_next() -> void:
	while not is_showing() and not _queue.is_empty():
		var request: Request = _queue.pop_front()
		if not request.is_orphaned() and not book.is_seen(request.id):
			_start(request)
	if not is_showing() and visible:
		visible = false
		set_process(false)
		if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
			_focus_before.grab_focus(true)
		_focus_before = null


func _start(request: Request) -> void:
	_current = request
	_step = 0
	if not visible:
		_focus_before = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		visible = true
		set_process(true)
	_show_step(0)
	if _card.is_visible_in_tree():
		_card.focus_next()


func _show_step(index: int) -> void:
	_leave_step()
	_step = index
	var step := _current.steps[index]
	_card.show_step(step.text_key, index, _current.steps.size())
	_layout()
	if step.is_task():
		# Nothing can be done in a game that stands still.
		_current.release()
		step.start(_finish_task.bind(step))


## Hiding a button while it is pressed reports the press twice: only the first one counts.
func _finish_task(step: GuideStep) -> void:
	if is_showing() and _current.steps[_step] == step:
		next()


func _leave_step() -> void:
	_current.steps[_step].stop()
	_current.hold()
	_let_go()


func _let_go() -> void:
	_holds_touch = false
	_card.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED


func _lets_through(point: Vector2) -> bool:
	if not is_showing():
		return false
	var target := _spotlight.target
	var window := target.grow(GuideSpotlight.PAD) if target.has_area() else Rect2()
	return _current.steps[_step].lets_through(point, window)


func _close(skipped: bool) -> void:
	var id := _current.id
	book.mark_seen(id)
	_end_current()
	guide_closed.emit(id, skipped)
	_start_next()


func _end_current() -> void:
	_current.steps[_step].stop()
	_let_go()
	_current.release()
	_current = null


## Places the card above or below the target, inside the screen.
func _layout() -> void:
	var target := _current.steps[_step].target_rect()
	target.position -= global_position
	_card.custom_minimum_size.x = minf(GuideCard.WIDTH, size.x - 2.0 * MARGIN.x)
	_card.size = _card.get_combined_minimum_size()
	var at := (size - _card.size) * 0.5
	if target.has_area():
		var center := target.get_center()
		at.x = center.x - _card.size.x * 0.5
		if center.y > size.y * 0.5:
			at.y = target.position.y - GuideSpotlight.PAD - GAP - _card.size.y
		else:
			at.y = target.end.y + GuideSpotlight.PAD + GAP
	if _current.steps[_step].is_at_bottom():
		at.y = size.y
	_card.position = at.clamp(MARGIN, (size - _card.size - MARGIN).max(MARGIN))
	_spotlight.target = target
	_spotlight.card = _card.get_rect()


## A guide that is showing or waiting, and the node it stops meanwhile.
class Request:
	extends RefCounted

	var id: StringName
	var steps: Array[GuideStep]
	## Instance id of the node to stop (0: none), so that a freed one is noticed.
	var _held_id := 0
	var _held_mode := Node.PROCESS_MODE_INHERIT
	var _is_held := false

	func _init(guide_id: StringName, guide_steps: Array[GuideStep], held: Node) -> void:
		id = guide_id
		steps = guide_steps
		if held != null:
			_held_id = held.get_instance_id()

	## True if the node this guide covers is gone.
	func is_orphaned() -> bool:
		return _held_id != 0 and not is_instance_id_valid(_held_id)

	func hold() -> void:
		var node := _held()
		if node != null and not _is_held:
			_is_held = true
			_held_mode = node.process_mode
			node.process_mode = Node.PROCESS_MODE_DISABLED

	func release() -> void:
		var node := _held()
		if node != null and _is_held:
			_is_held = false
			node.process_mode = _held_mode

	func _held() -> Node:
		return instance_from_id(_held_id) as Node if is_instance_id_valid(_held_id) else null
