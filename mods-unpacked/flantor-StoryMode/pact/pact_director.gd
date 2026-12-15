extends Node

# Build Communicator (#478): the ending the three translators open. A child of
# the Story Mode node on every peer. Values and text in data/pact.gd.
#
#   offer    The shop entry's limit follows the run's own state on each peer,
#            so loads, late joins and clients need nothing extra: open with
#            three translators in the dome, closed again once the last chain
#            breaks (the pact is about not breaking it).
#   begin()  Host: the entry was bought (gamemode/Storymode.gd). Play stops for
#            everyone; then, on every peer, the parley at the dome
#            (pact/parley.gd), the journey (pact/journey.gd) and the next
#            digger's landing back at the mine (pact/landing.gd), with every
#            player's keeper in it. The host's player one leads, the other
#            games follow (_net_led, _net_walk); splitscreen plays it in one
#            view. The host waits for slower teammates (WAIT_CLIENTS_S at
#            most), then the end screen comes up over the new dome.
# A run saved with the entry bought and the ending not over starts it again.
#
# Dev (editor): `-- --story --pact` buys it as soon as the keeper can move;
# `--pact=<scene>` starts at one of journey.gd SCENES, or `landing`;
# `--pactcast=keeper1,keeper3,...` plays it with these keepers (up to eight).

const Pact = preload("res://mods-unpacked/flantor-StoryMode/data/pact.gd")
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const EndGame = preload("res://mods-unpacked/flantor-StoryMode/endgame/end_game.gd")
static var _EndGame = EndGame  # calls go through this: lazy_preload makes const-preload calls slow

signal step(name: String)

const TEAM := "team1"

var journey = null
var parley = null
var landing = null
var music = null
var input = null
var state: String = ""               # "" | playing | done (this peer)
var steps: Array = []                # playtests
var waited: float = 0.0              # host: how long it waited for teammates
var _offer_t: float = 0.0
var _clients_done: Dictionary = {}   # host: peer id -> true
var _clients_in: Array = []          # host: the peers told the ending started (in the level then)
var _clients_in_set: bool = false    # host: _clients_in was recorded (else wait for every peer)
var _ghosts: Array = []
var _led: Array = []                 # client: the host's moves from before our journey began
var _walk_t: float = 0.0

const WALK_HZ := 15.0
const Puppet = preload("res://mods-unpacked/flantor-StoryMode/pact/keeper_puppet.gd")
static var _Puppet = Puppet  # calls go through this: lazy_preload makes const-preload calls slow


static func find():
	return Level.mode.get_node_or_null("StoryPact") if Level.mode != null and is_instance_valid(Level.mode) else null


func _ready() -> void:
	name = "StoryPact"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _step(s: String) -> void:
	steps.append(s)
	ModLoaderLog.info("Pact: " + s, Story.LOG)
	step.emit(s)


# --- the offer -------------------------------------------------------------------------

func _process(delta: float) -> void:
	_fade_ghosts(delta)
	_send_walk(delta)
	_offer_t -= delta
	if _offer_t > 0.0:
		return
	_offer_t = 0.5
	if state != "":
		# the mining music keeps away while the pact plays
		if not GameWorld.won and Audio.isMusicPlaying():
			Audio.stopMusic(0.0, 1.5)
		return
	if Level.mode == get_parent():
		_offer()


static func wanted() -> bool:
	return int(Data.ofOr(TEAM + ".inventory.translator", 0)) >= Pact.TRANSLATORS and not _EndGame.is_free()


func _offer() -> void:
	var id: String = TEAM + "." + Pact.ENTRY
	var limit: String = TEAM + "." + Pact.LIMIT
	if GameWorld.boughtUpgrades.has(id) or not GameWorld.upgrades.has(TEAM + ".storywin"):
		return
	var on: bool = GameWorld.upgrades.has(id)
	var want: bool = wanted() and not (GameWorld.won or GameWorld.lost)
	if want == on:
		return
	if want:
		if not GameWorld.isUpgradeLimitAvailable(limit):
			GameWorld.setUpgradeLimitAvailable(limit)
		GameWorld.updateAvailableUpgrades(TEAM)
	else:
		if GameWorld.isUpgradeLimitAvailable(limit):
			GameWorld.removeAvailableUpgradeLimit(limit)
		GameWorld.upgrades.erase(id)
	ModLoaderLog.info("Build Communicator %s" % ("is on offer" if want else "is gone from the shop"), Story.LOG)


# Host, once the run is set up: a save with it bought plays the ending again.
func resume() -> void:
	if SaveGame.currentLoadingSavegame:
		await GameWorld.savegame_loaded
	if not GameWorld.boughtUpgrades.has(TEAM + "." + Pact.ENTRY):
		if OS.has_feature("editor") and _Story.has_user_arg("pact"):
			await _dev()
		return
	await _playable()
	ModLoaderLog.info("A run saved with the communicator built: the ending starts again", Story.LOG)
	begin("")


func _playable() -> void:
	while Level.stage == null or not Level.stage.keeperInputStarted:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout


func _dev() -> void:
	await _playable()
	# a bare `--pact` reads "true": from the start (the parley at the dome)
	var from: String = _Story.user_arg("pact", "")
	begin("", "" if from == "true" else from)


# --- the ending ------------------------------------------------------------------------

# Host: every player's game plays the ending. `pid` built it. Returns whether
# it started.
func begin(pid: String, from: String = "") -> bool:
	var mode = get_parent()
	if not multiplayer.is_server() or not mode._can_end():
		return false
	mode._ending = true
	ModLoaderLog.info("The communicator is built (%s)" % pid, Story.LOG)
	_run(pid, from)
	return true


func _run(pid: String, from: String) -> void:
	var mode = get_parent()
	# The shop is open over a paused game; it closes first.
	var left: float = 3.0
	while left > 0.0 and GameWorld.paused:
		await get_tree().process_frame
		left -= get_process_delta_time()
	var chains: int = _EndGame.chains_broken()
	_note_clients_in()
	mode._to_clients(_net_start.bind(pid, chains, from))
	_ghost_monsters()
	await mode._stop_play()
	await _play(pid, chains, from)
	_waiting(not _all_done())
	var gone: float = 0.0
	while gone < Pact.WAIT_CLIENTS_S and not _all_done():
		await get_tree().process_frame
		gone += get_process_delta_time()
	waited = gone
	_step("end_screen")
	await mode._end_won(Pact.TITLE, Pact.SUBTITLE, false)


func _all_done() -> bool:
	if Network.is_offline_mode():
		return true
	var peers: PackedInt32Array = multiplayer.get_peers()
	for p: int in (_clients_in if _clients_in_set else Array(peers)):
		if peers.has(p) and not _clients_done.has(p):
			return false
	return true


# Host, right before an ending's start goes out: only the peers in the level get
# it; one still loading (or joining later) never plays it, so the host doesn't
# wait for it at the end. Subclasses with their own start (quota) call it too.
func _note_clients_in() -> void:
	_clients_in.clear()
	_clients_in_set = true
	if not Network.is_offline_mode():
		for c in Network.clients:
			if c.connection_state == Network.ConnectionState.LEVEL_STAGE_SYNC:
				_clients_in.append(c.peer_id)


# Host to clients: the ending starts here too (play stops with the host's
# _net_ending_start, which follows this).
@rpc("authority", "call_remote", "reliable")
func _net_start(pid: String, chains: int, from: String) -> void:
	var mode = get_parent()
	_ghost_monsters()
	var left: float = 5.0
	while left > 0.0 and not mode._ending:
		await get_tree().process_frame
		left -= get_process_delta_time()
	for i in 6:
		await get_tree().process_frame
	await _play(pid, chains, from)
	if is_inside_tree() and not Network.is_offline_mode():
		_net_done.rpc_id(1)
		# the host's end screen follows at once, unless someone is still watching
		await get_tree().create_timer(1.5).timeout
		_waiting(not GameWorld.won)


@rpc("any_peer", "call_remote", "reliable")
func _net_done() -> void:
	if multiplayer.is_server():
		_clients_done[multiplayer.get_remote_sender_id()] = true


# This peer's copy, start to finish.
func _play(pid: String, chains: int, from: String) -> void:
	if state != "":
		return
	state = "playing"
	_step("start")
	Level.moveHudOut()
	Audio.stopBattleMusic()
	Audio.stopMusic(0.0, 1.5)
	var me = _Story.local_keeper()
	music = load(Story.MOD_DIR + "pact/pact_music.gd").new()
	add_child(music)
	journey = load(Story.MOD_DIR + "pact/journey.gd").new()
	journey.music = music
	journey.cast = cast_now()
	journey.chains = chains
	journey.leader = multiplayer.is_server()
	journey.led.connect(_on_led)
	Level.stage.add_child(journey)
	for m: Array in _led:
		journey.follow(m[0], m[1])
	_led.clear()
	input = load(Story.MOD_DIR + "pact/pact_input.gd").new()
	input.owner_node = self
	input.deviceId = me.deviceId if me != null else 0
	input.globalInput = true
	input.integrate(Level.stage)
	input.tapped.connect(journey.tapped)
	journey.input = input
	if Keepers.isLocalMultiplayer() and me != null:
		input.only = me.deviceId
		await _one_view(me)
	if from == "":
		_step("parley")
		parley = load(Story.MOD_DIR + "pact/parley.gd").new()
		parley.chains = chains
		if parley.setup():
			Level.map.add_child(parley)
			await journey.play_world(parley)
		else:
			parley.free()
			parley = null
	if not is_inside_tree() or state != "playing":
		return
	if from != "landing":
		_step("journey")
		await journey.play(from if from != "" else "flight")
	# (a client whose host moved on first keeps the picture it was at)
	if not is_inside_tree() or state != "playing":
		return
	_step("landing")
	if parley != null and is_instance_valid(parley):
		parley.queue_free()
		parley = null
	landing = load(Story.MOD_DIR + "pact/landing.gd").new()
	if landing.setup():
		Level.map.add_child(landing)
		await journey.play_world(landing, "landing")
	else:
		landing.free()
		landing = null
	if not is_inside_tree() or state != "playing":
		return
	state = "done"
	_step("done")


# Every player's keeper, player one first (the same order on every peer).
func cast_now() -> Array:
	var out: Array = []
	if OS.has_feature("editor") and _Story.has_user_arg("pactcast"):
		var i: int = 0
		for id: String in _Story.user_arg("pactcast", "keeper1").split(",", false):
			out.append(_Puppet.spec_named(id, i % 4))
			i += 1
		return out
	var ks: Array = Keepers.getAll().filter(func(k): return is_instance_valid(k))
	ks.sort_custom(func(a, b): return str(a.playerId).naturalnocasecmp_to(str(b.playerId)) < 0)
	for k in ks:
		out.append(_Puppet.spec_of(k))
	if out.is_empty():
		out.append(_Puppet.spec_named("keeper1"))
	return out


# Splitscreen: everyone watches one picture from here on (vanilla's mine view
# takes the first player's view for the whole screen the same way).
func _one_view(me) -> void:
	journey.veil.color = Color(0, 0, 0, 0)
	journey.pic.visible = false
	journey.back.visible = false
	journey.fade(1.0, 0.4)
	await get_tree().create_timer(0.5).timeout
	if Level.viewports != null and is_instance_valid(Level.viewports) and is_instance_valid(me):
		Level.viewports.hideAllViewportsExcept(me.playerId)
		# moved out of the small view, it would stand in the big one
		for hud in get_tree().get_nodes_in_group("hud"):
			hud.visible = false
	journey.came_in = true
	await get_tree().process_frame


# --- everyone together ---------------------------------------------------------------------

func _on_led(what: String, data: Array) -> void:
	get_parent()._to_clients(_net_led.bind(what, data))


@rpc("authority", "call_remote", "reliable")
func _net_led(what: String, data: Array) -> void:
	if journey != null and is_instance_valid(journey):
		journey.follow(what, data)
	else:
		_led.append([what, data])


# Where player one walks in the city.
func _send_walk(delta: float) -> void:
	_walk_t -= delta
	if _walk_t > 0.0 or state != "playing" or journey == null or not is_instance_valid(journey) or not journey.leader or journey.scene_name != "city" or journey.scene == null:
		return
	_walk_t = 1.0 / WALK_HZ
	get_parent()._to_clients(_net_walk.bind(journey.scene.kx))


@rpc("authority", "call_remote", "unreliable_ordered")
func _net_walk(x: float) -> void:
	if journey != null and is_instance_valid(journey):
		journey.follow("walk", [x])


# "Waiting for the other players..." under the last picture, for whoever got
# there first.
func _waiting(on: bool) -> void:
	if journey != null and is_instance_valid(journey):
		journey.note = tr("story.beat.waiting") if on else ""


func local_keeper():
	return _Story.local_keeper()


# The end screen comes (Storymode._end_won, every peer): the keys go back to
# the game, the new dome stands behind it, then vanilla's ending music.
func run_over() -> void:
	if input != null and is_instance_valid(input) and not input.desintegrating:
		input.desintegrate()
	input = null
	var early: bool = state == "playing"
	state = "done"
	if journey != null and is_instance_valid(journey):
		_waiting(false)
		journey.close()
	if early and music != null:
		music.play("", 0.0, 0.0, 3.0)      # the host moved on first
	# _end_won fades whatever plays now: the music waits for that
	await get_tree().create_timer(3.0).timeout
	if not is_inside_tree():
		return
	var left: float = 40.0
	while left > 0.0 and music != null and music.at() >= 0.0:
		await get_tree().create_timer(0.5).timeout
		left -= 0.5
		if not is_inside_tree():
			return
	if music != null and music.at() >= 0.0:
		music.play("", 0.0, 0.0, 2.0)      # skipped early: the song has long to go
	Audio.startEnding()


# --- the wave that was on -----------------------------------------------------------------

# Monsters on screen when play stops are removed by the game at once; a still
# copy of each turns away and fades, so they leave rather than vanish.
func _ghost_monsters() -> void:
	var dome = Level.getDome(TEAM)
	if dome == null or Level.map == null:
		return
	for m in get_tree().get_nodes_in_group(TEAM + "-monster"):
		if not is_instance_valid(m) or not (m is Node2D):
			continue
		var src = null
		for c in m.find_children("*", "AnimatedSprite2D", true, false):
			if c.visible and c.sprite_frames != null:
				src = c
				break
		if src == null:
			continue
		var s := Sprite2D.new()
		s.texture = src.sprite_frames.get_frame_texture(src.animation, src.frame)
		s.material = src.material
		s.centered = src.centered
		s.offset = src.offset
		s.flip_h = src.flip_h
		s.top_level = true
		s.z_as_relative = false
		s.z_index = 30
		s.process_mode = Node.PROCESS_MODE_ALWAYS
		Level.map.add_child(s)
		s.global_transform = src.global_transform
		var away: float = 1.0 if m.global_position.x > dome.global_position.x else -1.0
		_ghosts.append({"s": s, "v": away * randf_range(30.0, 60.0), "t": 0.0})


func _fade_ghosts(delta: float) -> void:
	for g: Dictionary in _ghosts:
		if not is_instance_valid(g["s"]):
			continue
		g["t"] += delta
		if g["t"] > 0.7:
			g["s"].global_position.x += g["v"] * delta
			g["s"].modulate.a = clampf(1.0 - (g["t"] - 0.7) / 2.2, 0.0, 1.0)
		if g["t"] > 3.0:
			g["s"].queue_free()
	_ghosts = _ghosts.filter(func(g): return g["t"] <= 3.0 and is_instance_valid(g["s"]))
