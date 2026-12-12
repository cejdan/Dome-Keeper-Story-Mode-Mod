extends Node

# The two story endings (#96, #97), played by the Story Mode game mode node.
#
# Doom, the flee ending (a keeper boarded the ship before the horror's body
# died, #368): every camera is on the surface from the lift-off (Storymode
# calls watch()); once the ship has gone the lava breaks through round the
# dome, then the horror bursts out (endings/horror_rises.gd, #433), then it
# speaks (story beat "doom_thanks", tier 4), the monsters' last words float
# over the dome one by one at the current translation stage (all runes with
# no translators), then the end screen (the narration cards were cut, #424)
# "You Saved Yourself". Still a won run.
#
# Saved (the horror defeated): narration cards, then the end screen "The Planet
# Is Saved". The won boss finale calls Storymode.horror_defeated(); so does
# `-- --horror-defeated`.

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const Endings = preload("res://mods-unpacked/flantor-StoryMode/data/endings.gd")
const HR = preload("res://mods-unpacked/flantor-StoryMode/data/horror_rises.gd")
const StoryBeats = preload("res://mods-unpacked/flantor-StoryMode/beats/story_beats.gd")
static var _StoryBeats = StoryBeats  # calls go through this: lazy_preload makes const-preload calls slow

signal step(name: String)

var playing: String = ""
var last_step: String = ""


func _step(s: String) -> void:
	last_step = s
	ModLoaderLog.info("Ending: " + s, Story.LOG)
	step.emit(s)


func play_doom() -> void:
	playing = "doom"
	watch()
	# The lava breaks through at the surface (unless it already had: a keeper
	# who boarded in the breach's window), then the horror bursts out (#433).
	if not _breach_through():
		_step("breach")
		_scene("breach")
		await get_tree().create_timer(HR.BREAK_WAIT_S).timeout
	_step("horror")
	_scene("horror")
	await get_tree().create_timer(HR.SCENE_S).timeout
	_step("thanks")
	var beats = _StoryBeats.instance()
	if beats != null:
		await beats.play_now("doom_thanks")
	_step("last_words")
	var pd = load(Story.MOD_DIR + "pleas/plea_director.gd").instance()
	if pd != null:
		for line: String in Endings.DOOM_LAST_WORDS:
			pd.say("arrive", null, line, 3.6)
			await get_tree().create_timer(3.4).timeout
	if not Endings.DOOM_CARDS.is_empty():
		_step("cards")
		await _cards(Endings.DOOM_CARDS, "doom")
	_step("end_screen")


func play_saved() -> void:
	playing = "saved"
	_step("cards")
	await _cards(Endings.SAVED_CARDS, "saved")
	_step("end_screen")


# The lost ending (#162): the keeper fell to Velle.
func play_fallen() -> void:
	playing = "fallen"
	_step("cards")
	await _cards(load(Story.MOD_DIR + "data/boss_text.gd").FALLEN_CARDS, "doom")
	_step("end_screen")


# Too late (#369): the rising lava took the run. One ending whichever way
# (#434: a suit death during the rise, or nobody boarded in the surface
# breach's window; `cause` only says which): every camera goes to the dome;
# the lava breaks through there (unless it already had: the window ran out),
# then takes the ship (the #403 wreck); the horror bursts out
# (endings/horror_rises.gd); its last lines (beat too_late_thanks, the doom
# thanks without the thank you); the card; the end screen. Online the host
# leads; clients get each step.
func play_too_late(_cause: String) -> void:
	playing = "too_late"
	_step("surface")
	_scene("watch")
	await get_tree().create_timer(HR.WATCH_S + 0.3).timeout
	if not _breach_through():
		_step("breach")
		_scene("breach")
		await get_tree().create_timer(HR.BREAK_WAIT_S).timeout
	_step("wreck")
	_scene("wreck")
	await get_tree().create_timer(HR.WRECK_WAIT_S).timeout
	_step("horror")
	_scene("horror")
	await get_tree().create_timer(HR.SCENE_S).timeout
	_step("thanks")
	var beats = _StoryBeats.instance()
	if beats != null:
		await beats.play_now("too_late_thanks")
	_step("cards")
	await _cards(Endings.TOO_LATE_CARDS, "doom")
	_step("end_screen")


# --- the scene at the surface ------------------------------------------------------------
#
# The endings' surface scene (#433 flee, #434 too late), one step at a time on
# every peer: the host plays each step here and sends it to the clients.
#   "watch"   every local camera goes up to the dome (endings/surface_shot.gd),
#             framed to take in the ship and the ground round the dome
#   "breach"  the lava breaks through round the dome (RisingLava.breach_show(),
#             its look only: no beat or boarding window in an ending)
#   "wreck"   the lava takes the ship (RisingLava.breach_wreck(); the ground
#             shows broken at once if it wasn't here yet)
#   "horror"  the tentacles and the great eye burst out (endings/horror_rises.gd)
#             and every camera pulls back to show them
# Steps shown on this instance, in order (playtests).
var scene_steps: Array = []


# Host (or offline): every local camera on the surface, from the flee
# ending's lift-off (Storymode._ship_ending) on. Once.
func watch() -> void:
	if not scene_steps.has("watch"):
		_scene("watch")


func _scene(s: String) -> void:
	if not Network.is_offline_mode() and multiplayer.is_server():
		Network.rpc_if_state(_net_scene.bind(s), Network.ConnectionState.LEVEL_STAGE_SYNC)
	_scene_here(s)


@rpc("authority", "call_remote", "reliable")
func _net_scene(s: String) -> void:
	_scene_here(s)


func _scene_here(s: String) -> void:
	scene_steps.append(s)
	match s:
		"watch":
			var shot = _shot()
			if shot != null:
				shot.frame(HR.WATCH_DX, HR.WATCH_UP, HR.WATCH_W, HR.WATCH_H, HR.WATCH_S)
		"breach":
			var rise = load(Story.MOD_DIR + "endgame/rising_lava.gd").find()
			if rise != null:
				rise.breach_show()
		"wreck":
			var rise = load(Story.MOD_DIR + "endgame/rising_lava.gd").find()
			if rise != null:
				rise.breach_wreck()
		"horror":
			load(Story.MOD_DIR + "endings/horror_rises.gd").show_here()
			var shot = _shot()
			if shot != null:
				shot.frame(HR.SHOT_DX, HR.SHOT_UP, HR.SHOT_W, HR.SHOT_H, HR.PULL_S)


# This instance's surface shot: every local camera goes up to the dome and
# stays there (made the first time; null without a dome or a camera).
func _shot():
	var shot = get_node_or_null("StorySurfaceShot")
	if shot != null:
		return shot
	shot = load(Story.MOD_DIR + "endings/surface_shot.gd").new()
	if shot.setup():
		add_child(shot)
		return shot
	shot.free()
	return null


# The lava is through at the surface already (the breach began).
func _breach_through() -> bool:
	return load(Story.MOD_DIR + "endgame/surface_breach.gd").phase_now() != ""


var _card_input = null
# Card sets shown on this instance (a playtest checks there is one per ending).
var cards_shown: int = 0


# Online (#229): the host's cards show on every client too, each running at
# its own player's pace; the host's own cards decide when the ending moves on.
@rpc("authority", "call_remote", "reliable")
func _net_cards(cards: Array, mood: String) -> void:
	_cards(cards, mood)


# Closes cards still on screen (a client, when the host's end screen comes).
func close_cards() -> void:
	if _card_input != null and is_instance_valid(_card_input) and not _card_input.desintegrating:
		_card_input.desintegrate()
	_card_input = null


func _cards(cards: Array, mood: String) -> void:
	if not Network.is_offline_mode() and multiplayer.is_server():
		Network.rpc_if_state(_net_cards.bind(cards, mood), Network.ConnectionState.LEVEL_STAGE_SYNC)
	cards_shown += 1
	var box = load(Story.MOD_DIR + "endings/CardBox.gd").new()
	box.cards = cards
	box.mood = mood
	var i = load(Story.MOD_DIR + "beats/BeatInputProcessor.gd").new()
	i.popup = box
	var k = _Story.local_keeper()
	i.deviceId = k.deviceId if k != null else 0
	i.globalInput = true
	Level.stage.showPopup(box, null, "", LevelStage.PopupCanvas.GLOBAL)
	i.integrate(Level.stage)
	_card_input = i
	var done: Array = [false]
	box.finished.connect(func(): done[0] = true)
	i.onStop.connect(func(): done[0] = true)
	while not done[0]:
		await get_tree().process_frame
	if is_instance_valid(i) and not i.desintegrating:
		i.desintegrate()
	await get_tree().create_timer(0.8).timeout


# Retitles vanilla's end screen popup for the ending that was played.
static func retitle(popup, title: String, subtitle: String) -> void:
	# The endings reached (#484): every Story Mode ending's end screen comes
	# through here, on every instance.
	var seen = load("res://mods-unpacked/flantor-StoryMode/endings/endings_seen.gd")
	seen.record(seen.id_for_title(title))
	if popup == null or popup.get("titleLabel") == null:
		return
	popup.titleLabel.text = title
	var parent: Node = popup.titleLabel.get_parent()
	var sub: Label = Label.new()
	sub.name = "StorySubtitle"
	sub.text = subtitle
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.label_settings = load("res://gui/fontsettings/NormalFontSettings.tres")
	var box: Node = parent
	if parent is MarginContainer and parent.get_parent() is VBoxContainer:
		box = parent.get_parent()
		box.add_child(sub)
		box.move_child(sub, parent.get_index() + 1)
	else:
		parent.add_child(sub)
