class_name YatziGame
extends GameRoot
## The game: connects the rules ([YatziMatch]), the table with the dice ([DiceStage]), the
## controls ([GameHud]) and the player's progress ([Profile]).

## The dice lie still and the throw counts.
signal throw_ended
signal die_tapped

const _WRITE := preload("res://assets/audio/sfx/write.wav")
const _YATZI := preload("res://assets/audio/sfx/yatzi.wav")
const _UNLOCK := preload("res://assets/audio/sfx/unlock.wav")
const _FINISH := preload("res://assets/audio/sfx/finish.wav")
## Parameter for [method start]: true throws the saved game away.
const NEW_GAME := "new_game"

## Injected in tests; otherwise the autoload is used.
var save_game: SaveGameService
var current := YatziMatch.new()
var profile := Profile.new()
var stage := DiceStage.new()
var hud := GameHud.new()

## The chosen category, or -1. The first tap chooses, "Enter" (or a second tap) writes.
var _chosen := -1
## The player holds the dice cup.
var _is_shaking := false
var _sounds: StageSounds


func _ready() -> void:
	if save_game == null:
		save_game = get_node_or_null(^"/root/SaveGame") as SaveGameService
	profile = Profile.load_from(save_game)
	add_child(stage)
	_sounds = StageSounds.new(stage)
	add_child(_sounds)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	stage.settled.connect(_on_settled)
	hud.tray_space_changed.connect(stage.fit)
	hud.shake_started.connect(shake)
	hud.shake_ended.connect(let_go)
	hud.enter_pressed.connect(enter)
	hud.sheet.field_tapped.connect(tap_field)
	hud.result.again_pressed.connect(play_again)
	hud.result.menu_pressed.connect(func() -> void: exit_requested.emit())
	hud.result.skin_tapped.connect(use_skin)
	dress()
	# The containers settle at the end of the frame.
	(func() -> void: stage.fit(hud.tray_space())).call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch == null or not touch.pressed:
		return
	var index := stage.die_at(touch.position)
	if index >= 0:
		get_viewport().set_input_as_handled()
		tap_die(index)
	elif _chosen >= 0:
		_choose(-1)


func start(params: Dictionary) -> void:
	if params.get(NEW_GAME, false) == true:
		current = YatziMatch.new()
	if current.dice.has(0):
		stage.show_values(PackedInt32Array([1, 2, 3, 4, 5]), [])
	else:
		stage.show_values(current.dice, current.held)
	_refresh()
	if current.is_rolling:
		# The app was closed while the dice were in the air: throw them again.
		stage.throw(current.free_dice())
	_offer_guides()


func set_admin_mode(enabled: bool) -> void:
	super(enabled)
	profile.admin_mode = enabled
	dress()


func get_save_data() -> Dictionary:
	return current.to_dict() if current.is_started() else {}


func load_save_data(data: Dictionary) -> void:
	current = YatziMatch.from_dict(data)


func handle_back() -> bool:
	if super():
		return true
	if _chosen < 0:
		return false
	_choose(-1)
	return true


## Shows the skins in use.
func dress() -> void:
	if is_node_ready() or hud.is_inside_tree():
		stage.apply(profile)
		hud.dress(profile)
	if pause_button != null:
		var palette := profile.palette()
		YatziUi.dress_button(pause_button, palette.paper, palette.ink, 23)


## A whole throw at once, as a short tap does it.
func roll() -> void:
	shake()
	let_go()


## Takes the roll: the dice go into the cup and are shaken until [method let_go].
func shake() -> void:
	if not current.can_roll():
		return
	_chosen = -1
	_is_shaking = true
	current.begin_roll()
	stage.shake(current.free_dice())
	_refresh()


## Throws what is in the cup.
func let_go() -> void:
	if not _is_shaking:
		return
	_is_shaking = false
	stage.let_go()
	_refresh()


## While the game is paused nobody would notice the finger leaving the button.
func pause() -> void:
	let_go()


## Puts a die aside, or takes it back.
func tap_die(index: int) -> void:
	if not current.toggle_hold(index):
		return
	stage.set_held(index, current.held[index])
	_sounds.play(StageSounds.PLACE, -4.0)
	_sounds.buzz(10)
	_refresh()
	die_tapped.emit()


## Chooses a field; a second tap on it writes the points.
func tap_field(category: YatziRules.Category) -> void:
	if not current.can_score(category):
		return
	if _chosen == category:
		enter()
	else:
		_choose(category)


## Writes the throw into the chosen field.
func enter() -> void:
	if _chosen < 0:
		return
	var category := _chosen as YatziRules.Category
	_chosen = -1
	if current.score(category) < 0:
		return
	hud.sheet.field(category).write()
	_sounds.play(_WRITE)
	_sounds.buzz(16)
	_refresh()
	if current.is_finished():
		_finish()


func play_again() -> void:
	current = YatziMatch.new()
	hud.show_result(false)
	_refresh()


func use_skin(item: Cosmetic) -> void:
	if profile.equip(item):
		profile.save_to(save_game)
		dress()


## Where the tray is on the screen, for the guide.
func tray_rect() -> Rect2:
	return stage.tray_rect()


## The table and the score sheet: what the player compares to choose a field.
func score_rect() -> Rect2:
	return stage.table_rect().merge(hud.sheet.get_global_rect())


func chosen() -> int:
	return _chosen


func _offer_guides() -> void:
	if guides.offer(YatziGuides.BASICS, YatziGuides.basics(self), self):
		# The basics explain the cup too.
		guides.book.mark_seen(YatziGuides.CUP)
	else:
		guides.offer(YatziGuides.CUP, YatziGuides.cup(self), self)


func _choose(category: int) -> void:
	_chosen = category
	_refresh()


func _refresh() -> void:
	hud.show_state(current, _chosen, profile.stat(&"best"), _is_shaking)


func _on_settled(values: PackedInt32Array) -> void:
	current.finish_roll(values)
	_refresh()
	if YatziRules.score(YatziRules.Category.YATZI, values) > 0:
		_celebrate("GAME_YATZI")
		_sounds.play(_YATZI)
	throw_ended.emit()


func _celebrate(word_key: String) -> void:
	stage.cheer([0, 1, 2, 3, 4])
	hud.celebrate(profile.palette().scraps)
	hud.shout(tr(word_key))
	_sounds.buzz(60)


## Counts the game, saves the progress and shows the result.
func _finish() -> void:
	var finished_game := current
	var old_best := profile.stat(&"best")
	var unlocked := profile.record(finished_game)
	profile.save_to(save_game)
	# From now on a new game is saved, so that nothing counts twice.
	current = YatziMatch.new()
	await get_tree().create_timer(0.7, false).timeout
	if not is_inside_tree():
		return
	hud.result.show_result(finished_game.total(), old_best, unlocked, profile)
	hud.show_result(true)
	if finished_game.total() > old_best:
		hud.celebrate(profile.palette().scraps)
	_sounds.play(_FINISH if unlocked.is_empty() else _UNLOCK)
