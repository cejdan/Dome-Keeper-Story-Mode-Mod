extends "res://mods-unpacked/flantor-StoryMode/pact/pact_director.gd"

# Fill Quota's ending, "Quota Fulfilled" (#482, v2 #486). A child of the Story Mode
# node on every peer, built on the pact's director (#478): the same way of
# stopping play, playing the scenes on every peer with every player's keeper
# in them, the host's player one leading, and waiting for slower teammates.
# Values and text in data/quota.gd.
#
#   price    The shop entry's price follows the map's size on each peer
#            (Quota.PRICE_BY_SIZE: about half of what the map holds). Once
#            the last chain is broken the entry is gone (the end game has
#            the surface).
#   begin()  Host: Fill Quota was bought (gamemode/Storymode.gd). Then, on
#            every peer: the collection at the dome (quota/collect.gd), the
#            journey (quota/quota_journey.gd: ascent, dock, station, launch,
#            fall), the next keeper's landing at the mine (pact/landing.gd),
#            and the end screen, the next keeper's title theme playing on.
# A run saved with it bought and the ending not over starts it again.
#
# Dev (editor): `-- --story --quota` buys it as soon as the keeper can move;
# `--quota=<scene>` starts at one of quota_journey.gd QSCENES, or `landing`;
# `--quotacast=keeper1,keeper3,...` plays it with these keepers.

const Quota = preload("res://mods-unpacked/flantor-StoryMode/data/quota.gd")

var collect = null
var _price_t: float = 0.0


static func find():
	return Level.mode.get_node_or_null("StoryQuota") if Level.mode != null and is_instance_valid(Level.mode) else null


func _ready() -> void:
	name = "StoryQuota"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _step(s: String) -> void:
	steps.append(s)
	ModLoaderLog.info("Quota: " + s, Story.LOG)
	step.emit(s)


# --- the price ----------------------------------------------------------------------------

# (pact_director's _process calls this twice a second while nothing plays.)
func _offer() -> void:
	var id: String = TEAM + "." + Quota.ENTRY
	if not GameWorld.upgrades.has(id) or GameWorld.boughtUpgrades.has(id):
		return
	# From the last chain on the end game has the surface (the ship at the
	# dome, the rising lava): the hauler doesn't come any more.
	if _EndGame.is_free():
		GameWorld.upgrades.erase(id)
		ModLoaderLog.info("Fill Quota is gone from the shop: the last chain is broken", Story.LOG)
		return
	var want: int = price()
	var cost = GameWorld.upgrades[id].get("cost", {})
	if cost is Dictionary and int(cost.get("money", -1)) == want:
		return
	GameWorld.upgrades[id]["cost"] = {"money": want}
	ModLoaderLog.info("Fill Quota costs %s on this map (%s)" % [Quota.money(want), size_id()], Story.LOG)


static func size_id() -> String:
	if Level.map != null and is_instance_valid(Level.map) and Level.map.tileData != null:
		return str(Level.map.tileData.get_meta("story_map_size", "regular-huge"))
	return "regular-huge"


static func price() -> int:
	return Quota.price_for(size_id())


# Host, once the run is set up: a save with it bought plays the ending again.
func resume() -> void:
	if SaveGame.currentLoadingSavegame:
		await GameWorld.savegame_loaded
	if not GameWorld.boughtUpgrades.has(TEAM + "." + Quota.ENTRY):
		if OS.has_feature("editor") and _Story.has_user_arg("quota"):
			await _playable()
			var from: String = _Story.user_arg("quota", "")
			begin("", "" if from == "true" else from)
		return
	await _playable()
	ModLoaderLog.info("A run saved with the quota filled: the ending starts again", Story.LOG)
	begin("")


# --- the ending ----------------------------------------------------------------------------

func begin(pid: String, from: String = "") -> bool:
	var mode = get_parent()
	if not multiplayer.is_server() or not mode._can_end():
		return false
	mode._ending = true
	ModLoaderLog.info("Quota filled (%s): the collection vessel comes" % pid, Story.LOG)
	_run_quota(pid, from)
	return true


func _run_quota(pid: String, from: String) -> void:
	var mode = get_parent()
	var left: float = 3.0
	while left > 0.0 and GameWorld.paused:
		await get_tree().process_frame
		left -= get_process_delta_time()
	var q: int = price()
	mode._to_clients(_net_qstart.bind(pid, q, from))
	_ghost_monsters()
	await mode._stop_play()
	await _play_quota(pid, q, from)
	_waiting(not _all_done())
	var gone: float = 0.0
	while gone < Quota.WAIT_CLIENTS_S and not _all_done():
		await get_tree().process_frame
		gone += get_process_delta_time()
	waited = gone
	_step("end_screen")
	await mode._end_won(Quota.TITLE, subtitle(), false)


func subtitle() -> String:
	return Quota.subtitle(journey.cast.size() if journey != null and is_instance_valid(journey) else 1)


@rpc("authority", "call_remote", "reliable")
func _net_qstart(pid: String, q: int, from: String) -> void:
	var mode = get_parent()
	_ghost_monsters()
	var left: float = 5.0
	while left > 0.0 and not mode._ending:
		await get_tree().process_frame
		left -= get_process_delta_time()
	for i in 6:
		await get_tree().process_frame
	await _play_quota(pid, q, from)
	if is_inside_tree() and not Network.is_offline_mode():
		_net_done.rpc_id(1)
		await get_tree().create_timer(1.5).timeout
		_waiting(not GameWorld.won)


func _play_quota(_pid: String, _q: int, from: String) -> void:
	if state != "":
		return
	state = "playing"
	_step("start")
	Level.moveHudOut()
	Audio.stopBattleMusic()
	Audio.stopMusic(0.0, 1.5)
	var me = _Story.local_keeper()
	music = load(Story.MOD_DIR + "quota/quota_music.gd").new()
	music.dir = Story.MOD_DIR + "music/quota_"
	music.loops = []
	add_child(music)
	journey = load(Story.MOD_DIR + "quota/quota_journey.gd").new()
	journey.music = music
	journey.cast = cast_now()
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
		_step("collect")
		collect = load(Story.MOD_DIR + "quota/collect.gd").new()
		if collect.setup():
			Level.map.add_child(collect)
			await journey.play_world(collect, "collect")
		else:
			collect.free()
			collect = null
	if not is_inside_tree() or state != "playing":
		return
	if from != "landing":
		_step("journey")
		await journey.play(from if from != "" else "ascent")
	# (a client whose host moved on first keeps the picture it was at)
	if not is_inside_tree() or state != "playing":
		return
	_step("landing")
	# the old dome's ruin goes with the collection; the new one lands there
	if collect != null and is_instance_valid(collect):
		collect.queue_free()
		collect = null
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


# The end screen: the next keeper's title theme plays on behind it, as at the
# start of a run, instead of vanilla's ending music.
func run_over() -> void:
	if music == null or not is_instance_valid(music) or not music.vhas("title"):
		await super()
		return
	if input != null and is_instance_valid(input) and not input.desintegrating:
		input.desintegrate()
	input = null
	state = "done"
	if journey != null and is_instance_valid(journey):
		_waiting(false)
		journey.close()


func cast_now() -> Array:
	if OS.has_feature("editor") and _Story.has_user_arg("quotacast"):
		var out: Array = []
		var i: int = 0
		for id: String in _Story.user_arg("quotacast", "keeper1").split(",", false):
			out.append(_Puppet.spec_named(id, i % 4))
			i += 1
		return out
	return super()


# Where player one walks in the station.
func _send_walk(delta: float) -> void:
	_walk_t -= delta
	if _walk_t > 0.0 or state != "playing" or journey == null or not is_instance_valid(journey) or not journey.leader or journey.scene_name != "station" or journey.scene == null or not journey.scene.walking():
		return
	_walk_t = 1.0 / WALK_HZ
	get_parent()._to_clients(_net_walk.bind(journey.scene.kx))
