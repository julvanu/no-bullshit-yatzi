class_name YatziGame
extends GameRoot
## The game: connects the rules ([YatziMatch]), the table with the dice ([DiceStage]), the
## controls ([GameHud]) and the player's progress ([Profile]). Alone against the record, or two
## players who pass the phone on ([YatziDuel]).

## The dice lie still and the throw counts.
signal throw_ended
signal die_tapped

const _WRITE := preload("res://assets/audio/sfx/write.wav")
const _YATZI := preload("res://assets/audio/sfx/yatzi.wav")
const _UNLOCK := preload("res://assets/audio/sfx/unlock.wav")
const _FINISH := preload("res://assets/audio/sfx/finish.wav")
## Parameter for [method start]: true throws the saved game away.
const NEW_GAME := "new_game"
## Parameter for [method start]: true plays (or goes on with) the game for two on one phone.
const TWO_PLAYERS := "two_players"
## The game for two lies under this key beside the values of the game of one player, so that
## neither costs the player the other one.
const DUEL_DATA := "duel"
## How long the last points can be looked at before the phone is passed on, or the result comes.
const _LOOK_SEC := 0.7

## Injected in tests; otherwise the autoload is used.
var save_game: SaveGameService
## The score sheet that is being filled in.
var current: YatziMatch:
	get:
		return duel.current() if is_duel else solo
var solo := YatziMatch.new()
## The game for two; it is played while [member is_duel].
var duel := YatziDuel.new()
var is_duel := false
var profile := Profile.new()
var stage := DiceStage.new()
var hud := GameHud.new()

## The chosen category, or -1. The first tap chooses, "Enter" (or a second tap) writes.
var _chosen := -1
## The player holds the dice cup.
var _is_shaking := false
## The turn is over; the player still looks at what they have written.
var _is_passing := false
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
	hud.turn.ready_pressed.connect(take_turn)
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
	is_duel = params.get(TWO_PLAYERS, false) == true
	if params.get(NEW_GAME, false) == true:
		if is_duel:
			duel = YatziDuel.new()
		else:
			solo = YatziMatch.new()
	if current.dice.has(0):
		stage.show_values(PackedInt32Array([1, 2, 3, 4, 5]), [])
	else:
		stage.show_values(current.dice, current.held)
	_begin_turn()
	if current.is_rolling:
		# The app was closed while the dice were in the air: throw them again.
		stage.throw(current.free_dice())


func set_admin_mode(enabled: bool) -> void:
	super(enabled)
	profile.admin_mode = enabled
	dress()


func get_save_data() -> Dictionary:
	var data := solo.to_dict() if solo.is_started() else {}
	if duel.is_started():
		data[DUEL_DATA] = duel.to_dict()
	return data


func load_save_data(data: Dictionary) -> void:
	solo = YatziMatch.from_dict(data)
	var stored: Variant = data.get(DUEL_DATA)
	duel = YatziDuel.from_dict(stored as Dictionary if stored is Dictionary else {})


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
	if _is_passing or not current.can_roll():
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
	if not is_duel:
		if solo.is_finished():
			_finish()
	elif duel.is_finished():
		_finish()
	else:
		_pass_on()


func play_again() -> void:
	hud.show_part(hud.sheet)
	_begin_turn()


## The next player has the phone.
func take_turn() -> void:
	hud.show_part(hud.sheet)
	_refresh()
	_offer_guides()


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


## A turn begins, or goes on. Two players pass the phone on first, unless nobody has played yet;
## the guides wait for the buttons they point at.
func _begin_turn() -> void:
	var is_fresh := duel.turn == 0 and not duel.is_started()
	if is_duel and current.rolls_used == 0 and not is_fresh:
		_refresh()
		hud.turn.show_turn(duel)
		hud.show_part(hud.turn)
	else:
		take_turn()


## From now on it is the other one's turn, also in what is saved.
func _pass_on() -> void:
	_is_passing = true
	hud.roll_button.disabled = true
	duel.pass_on()
	await get_tree().create_timer(_LOOK_SEC, false).timeout
	_is_passing = false
	if is_inside_tree():
		_begin_turn()


func _offer_guides() -> void:
	if guides.offer(YatziGuides.BASICS, YatziGuides.basics(self), self):
		# The basics explain the cup too.
		guides.book.mark_seen(YatziGuides.CUP)
	else:
		guides.offer(YatziGuides.CUP, YatziGuides.cup(self), self)
	if is_duel:
		guides.offer(YatziGuides.DUEL, YatziGuides.duel(self), self)


func _choose(category: int) -> void:
	_chosen = category
	_refresh()


func _refresh() -> void:
	if is_duel:
		hud.show_players(duel)
	else:
		hud.show_record(profile.stat(&"best"))
	hud.show_state(current, _chosen, _is_shaking)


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
	var sheets: Array[YatziMatch] = [solo]
	if is_duel:
		sheets = duel.players
	var old_best := profile.stat(&"best")
	var unlocked: Array[Cosmetic] = []
	for sheet in sheets:
		unlocked.append_array(profile.record(sheet))
	profile.save_to(save_game)
	var finished_duel := duel
	# From now on a new game is saved, so that nothing counts twice.
	if is_duel:
		duel = finished_duel.rematch()
	else:
		solo = YatziMatch.new()
	_is_passing = true
	await get_tree().create_timer(_LOOK_SEC, false).timeout
	_is_passing = false
	if not is_inside_tree():
		return
	if sheets.size() > 1:
		hud.result.show_duel(finished_duel, old_best, unlocked, profile)
	else:
		hud.result.show_result(sheets[0].total(), old_best, unlocked, profile)
	hud.show_part(hud.result)
	if sheets.size() > 1 or sheets[0].total() > old_best:
		hud.celebrate(profile.palette().scraps)
	_sounds.play(_FINISH if unlocked.is_empty() else _UNLOCK)
