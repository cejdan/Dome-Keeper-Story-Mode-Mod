extends Node

# The Story Mode game mode node. LevelStage loads it from
# res://content/gamemode/storymode/Storymode.tscn (the mod takes over that path)
# and calls init(), afterInitialized() and getRunWeight().

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const Minerals = preload("res://mods-unpacked/flantor-StoryMode/data/minerals.gd")
static var _Minerals = Minerals  # calls go through this: lazy_preload makes const-preload calls slow
const Runes = preload("res://mods-unpacked/flantor-StoryMode/pleas/runes.gd")
static var _Runes = Runes  # calls go through this: lazy_preload makes const-preload calls slow
const StoryBeats = preload("res://mods-unpacked/flantor-StoryMode/beats/story_beats.gd")
static var _StoryBeats = StoryBeats  # calls go through this: lazy_preload makes const-preload calls slow
const SalePops = preload("res://mods-unpacked/flantor-StoryMode/hud/sale_pops.gd")
static var _SalePops = SalePops  # calls go through this: lazy_preload makes const-preload calls slow
const KeeperUpgrades = preload("res://mods-unpacked/flantor-StoryMode/gamemode/keeper_upgrades.gd")

const MONEY := "team1.inventory.money"

var runWeightOverride: int = -1
var _lost: bool = false


func init() -> void:
	# The horror's story beats (#23); fired through beats/story_beats.gd.
	add_child(load(Story.MOD_DIR + "beats/story_beats.gd").new())
	# The story endings (#96, #97).
	var endings = load(Story.MOD_DIR + "endings/ending_director.gd").new()
	endings.name = "StoryEndings"
	add_child(endings)
	# The monsters' pleas during waves (#91).
	add_child(load(Story.MOD_DIR + "pleas/plea_director.gd").new())
	# "+$5" over the dome for each piece sold (#121).
	add_child(_SalePops.new())
	# The keeper's lines about the depth heat (#146).
	add_child(load(Story.MOD_DIR + "hud/heat_talk.gd").new())
	# The boss sequence: Velle's chamber fight and what follows (#160).
	add_child(load(Story.MOD_DIR + "boss/boss_director.gd").new())
	# Build Communicator: the secret ending the translators open (#478).
	add_child(load(Story.MOD_DIR + "pact/pact_director.gd").new())
	# Fill Quota's ending (#482).
	add_child(load(Story.MOD_DIR + "quota/quota_director.gd").new())
	# The Suit Blaster on credit for a team stuck before the gate (#489).
	add_child(load(Story.MOD_DIR + "credit/credit.gd").new())
	Data.listen(self, "team1.dome.health")
	# upgradeAdded is the host's one signal for every purchase, a client's too (#229).
	GameWorld.upgradeAdded.connect(_on_upgrade_added)
	# Per-keeper shop entries (#265): a loaded save gets its keepers' limits, and
	# one from before #265 has the team's Heat Shielding tier moved to every
	# keeper, once vanilla has restored the upgrades and Data.
	if SaveGame.currentLoadingSavegame and multiplayer.is_server():
		GameWorld.savegame_loaded.connect(KeeperUpgrades.after_load, CONNECT_ONE_SHOT)
	ModLoaderLog.info("Story Mode run started (seed %d)" % Level.levelSeed, Story.LOG)


func afterInitialized() -> void:
	# Every player sees the money (#225); the rest is the host's.
	Level.addHudElement(load(Story.MOD_DIR + "hud/MoneyHud.tscn"), "team1")
	if not multiplayer.is_server():
		return
	# The level seed goes into the map data, which every save writes out, so a
	# load can restore it (#116, mod_main.gd prepareGameMode). A loaded map has it
	# already; an older save gets it from here on.
	if Level.map != null and Level.map.tileData != null and not Level.map.tileData.has_meta(Story.SEED_META):
		Level.map.tileData.set_meta(Story.SEED_META, Level.levelSeed)
	# Vanilla dev mode hands out 500 iron, 50 water and 20 cobalt; a Story Mode
	# run starts with empty pockets either way. A loaded save keeps its values.
	# A new run: the company's welcome memo opens once the keeper can move (#123).
	# A save restores Data after this runs, so a load is told apart by its flag.
	if not SaveGame.currentLoadingSavegame:
		_welcome()
	# The win condition's shop section (#144): vanilla adds only the mode's own
	# root, so the second root is added here, then its Retire Rich unlocked.
	# A save made before #144 gets it on load too.
	if not GameWorld.boughtUpgrades.has("team1." + WIN_ROOT):
		GameWorld.addUpgrade(WIN_ROOT, "team1")
		GameWorld.updateAvailableUpgrades("team1")
	# Story-only upgrades on vanilla tracks (#147) need the storyonly limit, which
	# the storymode root unlocks; a save made before it gets it here.
	if not GameWorld.isUpgradeLimitAvailable("team1.storyonly"):
		GameWorld.setUpgradeLimitAvailable("team1.storyonly")
		GameWorld.updateAvailableUpgrades("team1")
	if not Data.has(MONEY):
		Data.apply(MONEY, 0)
		Data.apply("team1.inventory.iron", 0)
		Data.apply("team1.inventory.water", 0)
		Data.apply("team1.inventory.sand", 0)
	for m: String in Minerals.ORDER:
		if not Data.has("team1.inventory." + m):
			Data.apply("team1.inventory." + m, 0)
		Data.listen(self, "team1.inventory." + m)
	# Translators installed at the dome (#93).
	Data.listen(self, "team1.inventory.translator")
	get_node("StoryPact").resume()
	get_node("StoryQuota").resume()
	get_node("StoryCredit").start()
	if OS.has_feature("editor") and _Story.has_user_arg("horror-defeated"):
		_dev_horror_defeated()


# The keeper's own log (#123): Halcyon's welcome memo, a moment after the run
# hands the keeper control, so the dome is on screen first. New runs only; a
# loaded save never shows it.
const WELCOME_DELAY := 1.2


func _welcome() -> void:
	while Level.stage == null or not Level.stage.keeperInputStarted:
		await get_tree().process_frame
	await get_tree().create_timer(WELCOME_DELAY, false).timeout
	_StoryBeats.fire(load(Story.MOD_DIR + "data/logs.gd").WELCOME)


# Retire Rich (#31, #54), shown as Fill Quota. Since #482 it costs about half
# of what the map holds (data/quota.gd PRICE_BY_SIZE) and plays its own ending,
# "Quota Fulfilled" (quota/quota_director.gd). The doom ending is the ship's
# escape (board_ship).
const RETIRE_ENTRY := "storyretirerich"
# Retire Rich's own root, the shop's top section (#144).
const WIN_ROOT := "storywin"
# Call for Evacuation (#303): free, refused. Halcyon's reply opens; nothing else.
const EVACUATE_ENTRY := "storyevacuate"
# Build Communicator (#478): on offer once three translators are in the dome.
const COMMUNICATOR_ENTRY := "storycommunicator"


# The keeper at the shop (the first in the dome, if the purchase came from a
# teammate's game, which the host isn't told).
func _buyer() -> String:
	var dome = Level.getDome("team1")
	var best: String = ""
	var near: float = INF
	for k in Keepers.getAll():
		if is_instance_valid(k) and dome != null:
			var d: float = k.global_position.distance_to(dome.global_position)
			if d < near:
				near = d
				best = k.playerId
	return best


# The shop's Suit Blaster entry is a stand-in: buying it grants the real gadget
# the way a gadget chest does (#18), to that keeper only (#265: the entry is
# per keeper, player2.storysuitblaster -> player2.suitblaster), as vanilla
# gives a keepersuit gadget to the keeper who picked it.
func _on_upgrade_added(id: String, teamId: String) -> void:
	# Every peer: Heat Shielding's last node shows as IV once bought (#379).
	KeeperUpgrades.on_upgrade_added(id)
	if not multiplayer.is_server():
		return
	if id == teamId + "." + RETIRE_ENTRY:
		# The run ends as a win, the company's way (#482). A load adds its
		# bought upgrades again: resume() sees to those.
		if not SaveGame.currentLoadingSavegame:
			get_node("StoryQuota").begin(_buyer())
		return
	if id == teamId + "." + EVACUATE_ENTRY:
		_StoryBeats.fire(load(Story.MOD_DIR + "data/logs.gd").EVACUATION)
		return
	if id == teamId + "." + COMMUNICATOR_ENTRY:
		# The run ends as a win, the creatures' way (#478, pact/pact_director.gd).
		# A load adds its bought upgrades again: resume() sees to those.
		if not SaveGame.currentLoadingSavegame:
			get_node("StoryPact").begin(_buyer())
		return
	if not id.begins_with("player") or not id.ends_with("." + KeeperUpgrades.BLASTER_ENTRY):
		return
	var pid: String = id.substr(0, id.find("."))
	var gid: String = pid + ".suitblaster"
	if not GameWorld.boughtUpgrades.has(gid):
		GameWorld.serverAddUpgrade(gid, teamId)
		ModLoaderLog.info("Suit Blaster granted to " + pid, Story.LOG)


func propertyChanged(property: String, oldValue, newValue) -> void:
	# A mineral delivered to the dome pays its dollar value. Inventory counts only
	# ever rise from deliveries; Story Mode never spends minerals.
	if property == "team1.inventory.translator":
		# Each translator the dome takes in moves the pleas one stage closer to
		# English, and the horror objects (#93).
		var n: int = int(newValue) if newValue != null else 0
		if n > (int(oldValue) if oldValue != null else 0):
			_Runes.set_stage(n)
			_StoryBeats.trigger("translator:%d" % n)
			ModLoaderLog.info("Translator %d installed: plea stage %d" % [n, _Runes.stage()], Story.LOG)
		return
	if property.begins_with("team1.inventory."):
		var type: String = property.substr(16)
		if _Minerals.is_mineral(type) and oldValue != null and newValue > oldValue:
			var pieces: int = int(newValue - oldValue)
			Data.changeByInt(MONEY, pieces * _Minerals.value_of(type))
			Data.changeByInt("team1.story.pieces", pieces)
			for _i in pieces:
				_SalePops.pop(_Minerals.value_of(type))
		return
	match property:
		"team1.dome.health":
			if newValue <= 0 and not GameWorld.lost and not _lost and not Data.ofOr("team1.dome.healthlocked", false):
				if Data.ofOr("team1.inventory.sand", 0) > 0 and Data.ofOr("team1.dome.autorepair", false):
					return
				_lose()


var _ending: bool = false


# The ship by the dome (#368, endgame/ship.gd): keeper `pid` boarded it. The
# host decides what that plays (Ship.board_kind()): before the horror's body
# is dead, the escape: the doom ending (#96), still a won run (vanilla Relic
# Hunt's win, minus the relic and the final wave); after the final dome battle,
# the way home: the saved ending (#97), which since #435 starts on its own
# (ship_home) unless a keeper reaches the hatch first, and takes every keeper.
# Between the two (the chase, the final battle) the ship is locked and this
# refuses. Online a client's keeper asks
# through StoryNet.ship_board. The escape waits for the whole team (#479): a
# keeper who boards before the rest is held aboard (Ship.hold_aboard) and the
# ending starts once every player's keeper is in (_process: a player who
# leaves isn't waited for). Returns whether the keeper boarded (the ending
# started, or it waits aboard).
func board_ship(pid: String) -> bool:
	if not multiplayer.is_server() or not _can_end():
		return false
	var Ship = load(Story.MOD_DIR + "endgame/ship.gd")
	var kind: String = Ship.board_kind()
	if kind == "":
		ModLoaderLog.info("Ship: %s can't board now (%s)" % [pid, Ship.phase()], Story.LOG)
		return false
	if kind == "doom" and _ship_wait(pid):
		return true
	_ending = true
	ModLoaderLog.info("Ship: %s boarded: the %s ending" % [pid, kind], Story.LOG)
	# The way home takes the whole team (#435), whoever reached the hatch.
	_ship_ending(Ship.ALL_ABOARD if kind == "saved" else pid, kind)
	return true


# Keepers held aboard for the escape (#479), host's list.
var _aboard: Array = []


# The escape (#479): `pid` is aboard; true while the ship still waits for
# someone (`pid` is then held aboard on every instance). Single-player, or
# the last one in: false, and it lifts off with `pid` as ever.
func _ship_wait(pid: String) -> bool:
	if not _aboard.has(pid):
		_aboard.append(pid)
	if _ship_waiting_for().is_empty():
		return false
	ModLoaderLog.info("Ship: %s aboard, waiting for %s" % [pid, _ship_waiting_for()], Story.LOG)
	_net_ship_aboard(pid)
	_to_clients(_net_ship_aboard.bind(pid))
	return true


func _ship_waiting_for() -> Array:
	var out: Array = []
	for k in _living():
		if not _aboard.has(k.playerId):
			out.append(k.playerId)
	return out


# Host: while someone waits aboard, the escape goes once nobody else is
# needed (a player left); if it can't be boarded any more (locked, or the run
# ended), whoever waited steps back out.
func _check_aboard() -> void:
	if _aboard.is_empty() or not multiplayer.is_server():
		return
	if not _can_end() or load(Story.MOD_DIR + "endgame/ship.gd").board_kind() != "doom":
		_aboard.clear()
		if _can_end():
			_net_ship_release()
			_to_clients(_net_ship_release)
		return
	if _ship_waiting_for().is_empty():
		board_ship(_aboard[-1])


# Host to clients (and the host itself): keeper `pid` is held aboard.
@rpc("authority", "call_remote", "reliable")
func _net_ship_aboard(pid: String) -> void:
	var ship = load(Story.MOD_DIR + "endgame/ship.gd").find()
	if ship != null:
		ship.hold_aboard(pid)


@rpc("authority", "call_remote", "reliable")
func _net_ship_release() -> void:
	var ship = load(Story.MOD_DIR + "endgame/ship.gd").find()
	if ship != null:
		ship.release_aboard()


# The way home on its own (#435): the final battle won and the monsters'
# thanks over (the boss director calls it; also after a load in the won
# state), nobody has to board. Every keeper is taken aboard, the ship lifts
# off, the saved ending. Host only; online it ends for everyone like boarding.
# Returns whether the ending started.
func ship_home() -> bool:
	if not multiplayer.is_server() or not _can_end():
		return false
	var Ship = load(Story.MOD_DIR + "endgame/ship.gd")
	if Ship.board_kind() != "saved":
		ModLoaderLog.info("Ship: no way home now (%s)" % Ship.phase(), Story.LOG)
		return false
	_ending = true
	ModLoaderLog.info("Ship: the battle is won: every keeper goes aboard", Story.LOG)
	_ship_ending(Ship.ALL_ABOARD, "saved")
	return true


func _ship_ending(pid: String, kind: String) -> void:
	# A teammate still fighting Velle (online) stops with everyone.
	var boss = get_node_or_null("StoryBoss")
	if boss != null and boss.has_method("ship_left"):
		boss.ship_left()
	await _stop_play()
	var endings = get_node_or_null("StoryEndings")
	# Every camera goes to the surface and stays: the flee ending (#433) to see
	# the ship go and the horror burst out after it; the way home (#435) to
	# see the ship go, wherever a keeper was.
	if endings != null:
		endings.watch()
	# The lift-off, on every instance; the ending once it is out of sight.
	var ship = load(Story.MOD_DIR + "endgame/ship.gd").find()
	if ship != null:
		_to_clients(_net_ship_lift.bind(pid))
		await ship.lift_off(pid)
	var Endings = load(Story.MOD_DIR + "data/endings.gd")
	if kind == "doom":
		if endings != null:
			await endings.play_doom()
		await _end_won(Endings.DOOM_TITLE, Endings.DOOM_SUBTITLE)
	else:
		if endings != null:
			await endings.play_saved()
		await _end_won(Endings.SAVED_TITLE, Endings.SAVED_SUBTITLE)


# Host to clients: the ship lifts off with `pid` aboard.
@rpc("authority", "call_remote", "reliable")
func _net_ship_lift(pid: String) -> void:
	var ship = load(Story.MOD_DIR + "endgame/ship.gd").find()
	if ship != null:
		ship.lift_off(pid)


# The saved ending's hook (#97). It plays the saved ending (narration cards),
# then ends the run as a win on the end screen "The Planet Is Saved". Since
# #368 a won final battle leaves the run to the ship (since #435 it takes every
# keeper aboard on its own, ship_home); this stays for `-- --story
# --horror-defeated` and for a run with no ship.
# Returns false, and does nothing, when the run is already won, lost or playing
# an ending; true when the ending started. The ending runs on its own; the
# caller need not await it. The boss director calls it when the finale is won;
# so does `-- --story --horror-defeated` once keeper input has started.
func horror_defeated() -> bool:
	if not multiplayer.is_server() or not _can_end():
		return false
	_ending = true
	_saved_ending()
	return true


func _saved_ending() -> void:
	ModLoaderLog.info("The horror is defeated: the planet is saved", Story.LOG)
	await _stop_play()
	var endings = get_node_or_null("StoryEndings")
	if endings != null:
		await endings.play_saved()
	var Endings = load(Story.MOD_DIR + "data/endings.gd")
	await _end_won(Endings.SAVED_TITLE, Endings.SAVED_SUBTITLE)


func _can_end() -> bool:
	return not (GameWorld.won or GameWorld.lost or _lost or _ending)


# True while an ending plays or the run is lost: story beats wait (#96, #97).
func is_ending() -> bool:
	return _ending or _lost


# Online (#229): the host runs every story ending (the ship's doom, the
# saved ending, the boss's lost ending) and tells the clients each step: the
# start (_net_ending_start), the cards (StoryEndings._net_cards), the end screen
# (_end_won / _end_fallen). This is the one way an ending reaches a client; the
# boss director only decides on the host (#230). The dome falling is vanilla's
# way instead: every instance sees team1.dome.health reach 0 and runs _lose().
# Clients in the level get `call`; offline there are none.
func _to_clients(call: Callable) -> void:
	if not Network.is_offline_mode() and multiplayer.is_server():
		Network.rpc_if_state(call, Network.ConnectionState.LEVEL_STAGE_SYNC)


# Frames left until a client's input processors are cleared for an ending
# (the ending's boxes integrate after that); see beats/story_beats.gd.
var _settle: int = 0


func settling() -> bool:
	return _settle > 0


func _process(_delta: float) -> void:
	if _settle > 0:
		_settle -= 1
	if not _aboard.is_empty():
		_check_aboard()
	_dead_acc += _delta
	if _dead_acc >= 0.5:
		_dead_acc = 0.0
		_check_dead()


# Host to clients: an ending starts; this player's controls go too.
@rpc("authority", "call_remote", "reliable")
func _net_ending_start(lost: bool) -> void:
	if _ending or _lost:
		return
	if lost:
		_lost = true
	else:
		_ending = true
	_settle = 4
	_stop_play()


# Takes the keeper's controls and ends the waves, for an ending.
func _stop_play() -> void:
	_to_clients(_net_ending_start.bind(_lost))
	Level.stage.stopKeeperInput()
	for mm in get_tree().get_nodes_in_group("monster-manager"):
		mm.disabled = true
		if mm.has_method("instantlyKillWave"):
			mm.instantlyKillWave()
	# stopKeeperInput clears every input processor (the shop's too) on the input
	# system's next frame; the ending's own boxes integrate after that.
	for i in 3:
		await get_tree().process_frame


# Vanilla Relic Hunt's win, with the end screen retitled for the ending played.
# Online, every player's instance runs it (the host's call).
@rpc("authority", "call_remote", "reliable")
func _end_won(title: String, subtitle: String, win_music: bool = true) -> void:
	_to_clients(_end_won.bind(title, subtitle, win_music))
	GameWorld.handleGameWon()
	# The endings reached (#484), by the end screen's title, on every instance
	# (each player keeps their own). Here and not at the end screen 6.5 s on:
	# a client the host takes back to the loadout first would never get there.
	var Seen = load(Story.MOD_DIR + "endings/endings_seen.gd")
	Seen.record(Seen.id_for_title(title))
	Audio.stopBattleMusic()
	if not win_music:
		# The pact (#478) and the quota (#482) play their own music out;
		# vanilla's follows it.
		for n: String in ["StoryPact", "StoryQuota"]:
			if get_node(n).state != "":
				get_node(n).run_over()
	# Vanilla's win music (#398). Audio.startEnding only plays from a silent
	# music player: with a track on it fades that and calls itself again
	# with a delay, and from then on it only ever reschedules. Since #368 the
	# mining music can be on by now (the walk to the ship), so it fades here.
	var player = Audio.get_node_or_null("Music")
	if player != null and player.playing:
		Audio.stopMusic(0.0, 2.0)
	await get_tree().create_timer(2.5).timeout
	if win_music:
		if player != null and player.playing:
			player.stop()
		Audio.startEnding()
	await get_tree().create_timer(4.0).timeout
	var popup = load("res://content/gamemode/relichunt/RunFinishedPopup.tscn").instantiate()
	popup.init(multiplayer.is_server())
	load(Story.MOD_DIR + "endings/ending_director.gd").retitle(popup, title, subtitle)
	_show_end(popup)


# End screens shown on this instance (a playtest checks there is one).
var end_screens: int = 0


# Shows the run's end screen, once per run on this instance. A client still
# reading the ending's cards when the host's end screen comes has them closed.
func _show_end(popup, delete_autosave: bool = true) -> void:
	if end_screens > 0:
		popup.queue_free()
		ModLoaderLog.warning("A second end screen was refused", Story.LOG)
		return
	end_screens += 1
	var endings = get_node_or_null("StoryEndings")
	if endings != null and not multiplayer.is_server():
		endings.close_cards()
	Level.stage.showEndingPanel(popup)
	if delete_autosave:
		SaveGame.delete_autosave()


# Dev command (editor only): `-- --story --horror-defeated` plays the saved
# ending as soon as the keeper can move.
func _dev_horror_defeated() -> void:
	while Level.stage == null or not Level.stage.keeperInputStarted:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	ModLoaderLog.info("Dev command: horror defeated", Story.LOG)
	horror_defeated()


func _lose() -> void:
	_lost = true
	# The dome fell while it fought Velle's tentacles (#162): the lost ending.
	var boss = get_node_or_null("StoryBoss")
	var fallen: bool = boss != null and _Story.boss_active()
	if fallen and multiplayer.is_server():
		boss.dome_lost()
	Level.moveHudOut()
	GameWorld.lost = true
	var delay: float = Level.stage.playGameLostAnimation()
	await get_tree().create_timer(delay).timeout
	Audio.sound("lose")
	await get_tree().create_timer(0.2).timeout
	GameWorld.handleGameLost()
	Audio.startGameOver(1.0)
	await get_tree().create_timer(5.0).timeout
	var popup = load("res://content/gamemode/relichunt/RunFinishedPopup.tscn").instantiate()
	popup.init(multiplayer.is_server())
	if fallen:
		var BossText = load(Story.MOD_DIR + "data/boss_text.gd")
		load(Story.MOD_DIR + "endings/ending_director.gd").retitle(popup, BossText.FALLEN_TITLE, BossText.FALLEN_SUBTITLE)
	_show_end(popup, false)


# The keeper died in the boss sequence (#160): the run ends in failure. The
# boss director calls this once, on the host; clients follow (#229).
func keeper_lost() -> void:
	if not multiplayer.is_server() or not _can_end():
		return
	_lost = true
	ModLoaderLog.info("The keeper is lost: the run ends in failure", Story.LOG)
	await _stop_play()
	# The lost ending (#162): the planet's end, told in cards.
	var endings = get_node_or_null("StoryEndings")
	if endings != null:
		await get_tree().create_timer(1.5).timeout
		await endings.play_fallen()
	await _end_fallen()


# Too late (#369, endgame/rising_lava.gd): after the last chain the lava rose
# to the surface and nobody boarded the ship in the window after it (#406;
# `cause` "surface"),
# or a keeper died in the suit before anyone entered the lair (`cause` "lava"
# or "gas", `pid` that keeper). The run ends in failure for everyone: play
# stops, the moment plays on every instance (the lost keeper sinks into the
# lava; the window's end shakes and roars), then one ending for both (#434,
# endings/ending_director.gd play_too_late: the lava takes the ship, the horror
# bursts out, its last lines, the card, the end screen). The host decides (a
# client's keeper asks through StoryNet.too_late). Returns whether it started.
func too_late(cause: String, pid: String = "") -> bool:
	if not multiplayer.is_server() or not _can_end():
		return false
	# #479 (co-op): a keeper's suit death in the rise only takes that keeper
	# while another lives; the rest can still escape (the ship waits only for
	# the living). The last one dying, or the surface window, is the loss.
	if cause != "surface" and pid != "" and Keepers.getAll().size() > 1:
		var dead: Array = escape_dead()
		if not dead.has(pid):
			dead.append(pid)
			Data.apply(ESCAPE_DEAD, ",".join(PackedStringArray(dead)))
		if not _living().is_empty():
			ModLoaderLog.info("Too late for %s (%s): the others can still escape" % [pid, cause], Story.LOG)
			_keeper_died(pid, cause)
			_to_clients(_net_keeper_died.bind(pid, cause))
			return false
	_lost = true
	ModLoaderLog.info("Too late (%s%s): the run ends in failure" % [cause, ", " + pid if pid != "" else ""], Story.LOG)
	_too_late_run(cause, pid)
	return true


func _too_late_run(cause: String, pid: String) -> void:
	await _stop_play()
	_to_clients(_net_too_late.bind(cause, pid))
	_too_late_fx(cause, pid)
	var Flood = load(Story.MOD_DIR + "data/rising_lava.gd")
	await get_tree().create_timer(Flood.SURFACE_HOLD_S if cause == "surface" else Flood.DEATH_HOLD_S).timeout
	var endings = get_node_or_null("StoryEndings")
	if endings != null:
		await endings.play_too_late(cause)
	await _end_too_late()


# #479: the keepers who died in the rise (co-op), host's word, kept in Data
# so a save keeps them dead.
const ESCAPE_DEAD := "team1.story.escapedead"


static func escape_dead() -> Array:
	var s: String = str(Data.ofOr(ESCAPE_DEAD, ""))
	return [] if s == "" else Array(s.split(","))


func _living() -> Array:
	var dead: Array = escape_dead()
	return Keepers.getAll().filter(func(k): return k != null and is_instance_valid(k) and not dead.has(k.playerId))


@rpc("authority", "call_remote", "reliable")
func _net_keeper_died(pid: String, cause: String) -> void:
	_keeper_died(pid, cause)


# Every instance: keeper `pid` died in the rise while others live (#479). The
# too-late moment for it alone; then it's gone (hidden, out of play, kept at
# the dome so its camera stays on the dome and the ship), and its player sees
# "You died" until the ending takes the cameras.
# `cause` "": a load or late join with it already dead (_check_dead): no moment, no wait.
func _keeper_died(pid: String, cause: String) -> void:
	var k = Keepers.getKeeper(pid) if Keepers.hasKeeper(pid) else null
	if k == null or not is_instance_valid(k) or _gone.has(k):
		return
	_gone[k] = true
	if cause != "":
		_too_late_fx(cause, pid)
	k.disabled = true
	if k.focussedUsable != null and is_instance_valid(k.focussedUsable):
		k.focussedUsable.unfocusUse(k)
	k.focussedUsable = null
	if cause != "":
		await get_tree().create_timer(1.4).timeout
	if not is_instance_valid(k):
		return
	k.visible = false
	if k.isInsideStation:
		k.exitStation()
	k.global_position = Level.getDome("team1").global_position
	if "velocity" in k:
		k.velocity = Vector2.ZERO
	if k.is_multiplayer_authority() and Level.viewports != null:
		var cam = Level.viewports.getPlayerCam(pid)
		if cam != null:
			var layer := CanvasLayer.new()
			layer.name = "StoryYouDied"
			layer.layer = 50
			var label := Label.new()
			label.text = load(Story.MOD_DIR + "data/endings.gd").YOU_DIED
			label.set_anchors_preset(Control.PRESET_FULL_RECT)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.add_theme_font_size_override("font_size", 24)
			label.add_theme_color_override("font_color", Color("ffb0a8"))
			label.add_theme_color_override("font_outline_color", Color("1a0606"))
			label.add_theme_constant_override("outline_size", 6)
			layer.add_child(label)
			cam.add_child(layer)
			you_died_shown.append(pid)
			# Gone once the ending takes the cameras (it plays for everyone).
			while is_instance_valid(layer) and not is_ending():
				await get_tree().process_frame
			if is_instance_valid(layer):
				layer.queue_free()


# "You died" lines shown on this instance (playtests).
var you_died_shown: Array = []
# Keeper nodes made dead here (#479).
var _gone: Dictionary = {}
var _dead_acc: float = 0.0
var _dead_seen: Dictionary = {}


# Every instance, twice a second while the rise's rule is on: a keeper the
# host has in escapedead but this instance still shows alive (a load, a late
# join) is made dead, quietly. Past the rise (the lair) it's ignored.
func _check_dead() -> void:
	if str(Data.ofOr(ESCAPE_DEAD, "")) == "" or is_ending():
		return
	if not load(Story.MOD_DIR + "endgame/rising_lava.gd").ends_run():
		return
	var dead: Array = escape_dead()
	for k in Keepers.getAll():
		if k != null and is_instance_valid(k) and dead.has(k.playerId) and not _gone.has(k):
			# Seen twice first: a live death's own moment (its RPC) comes first.
			if not _dead_seen.has(k):
				_dead_seen[k] = true
				continue
			ModLoaderLog.info("Too late for %s (dead before the load)" % k.playerId, Story.LOG)
			_keeper_died(k.playerId, "")
	# Everyone listed dead (a load of a co-op save with fewer players): the loss.
	if multiplayer.is_server() and _living().is_empty() and _can_end():
		_lost = true
		_too_late_run("lava", "")


# Host to clients: the "too late" moment.
@rpc("authority", "call_remote", "reliable")
func _net_too_late(cause: String, pid: String) -> void:
	_too_late_fx(cause, pid)


# Too-late moments shown on this instance (playtests).
var too_late_shown: Array = []


# The moment, on this instance: the lost keeper glows and sinks away into the
# lava; at the window's end, a roar and a jolt. The lava takes the ship in the
# ending's scene after it, the same either way (#434, ending_director.gd).
func _too_late_fx(cause: String, pid: String) -> void:
	too_late_shown.append(cause)
	var Sfx = load(Story.MOD_DIR + "boss/sfx.gd")
	if cause == "surface":
		InputSystem.shake(22.0, 0.8, 12.0)
		Sfx.play("roar", -1.0, 0.55)
		return
	InputSystem.shake(12.0, 0.8, 14.0)
	Sfx.play("keeper_down", -4.0, 0.8)
	Sfx.play("roar", -10.0, 0.5)
	var k = Keepers.getKeeper(pid) if pid != "" and Keepers.hasKeeper(pid) else null
	if k != null and is_instance_valid(k):
		var tw: Tween = k.create_tween()
		tw.tween_property(k, "modulate", Color(1.6, 0.55, 0.2, 1.0), 0.35)
		tw.tween_property(k, "modulate", Color(1.2, 0.3, 0.1, 0.0), 1.0)


# The too-late end screen. Online, every player's instance runs it.
@rpc("authority", "call_remote", "reliable")
func _end_too_late() -> void:
	_to_clients(_end_too_late)
	Level.moveHudOut()
	GameWorld.lost = true
	await get_tree().create_timer(1.2).timeout
	Audio.sound("lose")
	await get_tree().create_timer(0.2).timeout
	GameWorld.handleGameLost()
	Audio.startGameOver(1.0)
	await get_tree().create_timer(5.0).timeout
	var popup = load("res://content/gamemode/relichunt/RunFinishedPopup.tscn").instantiate()
	popup.init(multiplayer.is_server())
	var Endings = load(Story.MOD_DIR + "data/endings.gd")
	load(Story.MOD_DIR + "endings/ending_director.gd").retitle(popup, Endings.TOO_LATE_TITLE, Endings.TOO_LATE_SUBTITLE)
	_show_end(popup)


# The lost ending's end screen. Online, every player's instance runs it.
@rpc("authority", "call_remote", "reliable")
func _end_fallen() -> void:
	_to_clients(_end_fallen)
	Level.moveHudOut()
	GameWorld.lost = true
	await get_tree().create_timer(1.2).timeout
	Audio.sound("lose")
	await get_tree().create_timer(0.2).timeout
	GameWorld.handleGameLost()
	Audio.startGameOver(1.0)
	await get_tree().create_timer(5.0).timeout
	var popup = load("res://content/gamemode/relichunt/RunFinishedPopup.tscn").instantiate()
	popup.init(multiplayer.is_server())
	var BossText = load(Story.MOD_DIR + "data/boss_text.gd")
	load(Story.MOD_DIR + "endings/ending_director.gd").retitle(popup, BossText.FALLEN_TITLE, BossText.FALLEN_SUBTITLE)
	_show_end(popup)


# Vanilla Relic Hunt's run weight (Relichunt.gd). Story Mode's own iron term
# arrives with the waves ticket.
func getRunWeight(teamId: String) -> float:
	if runWeightOverride != -1:
		return float(runWeightOverride)
	var weight: float = 10.0 + float(Data.ofOr(teamId + ".monsters.additionalwaveweight", 0))
	# Relic Hunt's run weight, except that every delivered mineral piece (bronze
	# through diamond, iron included) counts as one iron (#30, #53).
	weight += Data.ofOr(teamId + ".story.pieces", 0) * 0.6
	weight += Data.ofOr("inventory.totalsand", 0) * 2.2
	weight += Data.ofOr("inventory.totalwater", 0) * 1.2
	weight += Data.ofOr(teamId + ".inventory.gadget", 0) * 8
	weight += Data.ofOr(teamId + ".inventory.powercore", 0) * 8
	var cycle = Data.of(teamId + ".monsters.cycle")
	var cycleWeight = round(cycle * ((9 + Level.difficulty(teamId)) + cycle * 0.15)) + cycle * 2
	weight += cycleWeight * Data.of(teamId + ".monstermodifiers.cyclesrunweightmodifier")
	weight += GameWorld.additionalRunWeight
	weight *= 1.0 + Level.difficulty(teamId) * 0.1
	weight *= Data.of(teamId + ".monsters.strengthmodfromplayercount")
	return max(15, weight) * Data.of(teamId + ".monstermodifiers.totalrunweightmodifier")
