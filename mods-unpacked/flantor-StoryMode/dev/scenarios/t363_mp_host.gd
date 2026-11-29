extends "res://mods-unpacked/flantor-StoryMode/dev/mp_scenario.gd"

# #363 (the End game 2.0 sweep), host half of the co-op run through the
# cutscene, the rise and the lair, two Engineers online. The host digs shaft
# A up from the ocean (dev) and breaks nine chains quietly; the CLIENT's
# keeper breaks the last one with its drill (real input): the cutscene plays
# on both (the host leads the beat); the lava rises on both; the client's
# keeper dives into the lair and drills through the membrane (real input):
# the host records it, the lava stops for both, the boss_chamber beat, the
# fight starts. Pair: t363_mp_client.

const EndGame = preload("res://mods-unpacked/flantor-StoryMode/endgame/end_game.gd")
static var _EndGame = EndGame  # calls go through this: lazy_preload makes const-preload calls slow
const Anchors = preload("res://mods-unpacked/flantor-StoryMode/map/chain_anchors.gd")
static var _Anchors = Anchors  # calls go through this: lazy_preload makes const-preload calls slow
const Ship = preload("res://mods-unpacked/flantor-StoryMode/endgame/ship.gd")
static var _Ship = Ship  # calls go through this: lazy_preload makes const-preload calls slow
const LastChain = preload("res://mods-unpacked/flantor-StoryMode/endgame/last_chain.gd")
static var _LastChain = LastChain  # calls go through this: lazy_preload makes const-preload calls slow
const RisingLava = preload("res://mods-unpacked/flantor-StoryMode/endgame/rising_lava.gd")
static var _RisingLava = RisingLava  # calls go through this: lazy_preload makes const-preload calls slow
const Director = preload("res://mods-unpacked/flantor-StoryMode/boss/boss_director.gd")
static var _Director = Director  # calls go through this: lazy_preload makes const-preload calls slow
const Cut = preload("res://mods-unpacked/flantor-StoryMode/data/last_chain.gd")
const StoryBeats = preload("res://mods-unpacked/flantor-StoryMode/beats/story_beats.gd")
static var _StoryBeats = StoryBeats  # calls go through this: lazy_preload makes const-preload calls slow
const Base = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t370_maze.gd")
const TIMEOUT := 600


func boot() -> Dictionary:
	return {"loadout": true, "nethost": true}


func _client_keeper(h):
	for k in Keepers.getAll():
		if k.peerId != h.multiplayer.get_unique_id():
			return k
	return null


func run(h) -> void:
	if not await host_start(h):
		return
	var ok: bool = await h.until(func(): return _Anchors.find() != null and _Ship.find() != null and _LastChain.find() != null and _RisingLava.find() != null, 20.0)
	if not h.check("host: every end-game piece is built", ok):
		return
	h.mute_beats()
	var played: Array = Array(str(Data.ofOr(_StoryBeats.PLAYED, "")).split(",", false))
	played.erase(Cut.BEAT_ID)
	played.erase("boss_chamber")
	Data.apply(_StoryBeats.PLAYED, ",".join(PackedStringArray(played)))
	h.disable_waves()
	load("res://mods-unpacked/flantor-StoryMode/dev/boss_dev.gd").give_gear()
	var base = Base.new()
	base.rise = _RisingLava.find()
	base.lava = Level.map.get_node("StoryLavaField")
	base.ocean = Level.map.tileData.get_meta("story_ocean")
	base.ceiling = int(base.ocean["ceiling"])
	base.top = int(base.ocean["top"])
	var ceiling: int = base.ceiling
	var ship = _Ship.find()
	var anchors = _Anchors.find()
	var cut = _LastChain.find()
	var steps: Array = []
	cut.step_changed.connect(func(s): steps.append(s))
	await base.dig_clean(h, Vector2i(3, 98), Vector2i(4, ceiling))
	var td = Level.map.tileData
	var cells: Array = []
	for y in range(int(base.ocean["ceiling"]), int(base.ocean["top"]) + 2):
		for x in range(int(base.ocean["x0"]) - 2, int(base.ocean["x1"]) + 3):
			cells.append(Vector2i(x, y))
	await h.reveal(cells)
	# Nine chains quietly; the one nearest the ship is the client's.
	var home: Vector2 = ship.to_global(ship.ocean_home)
	var list: Array = anchors.anchors.duplicate()
	list.sort_custom(func(x, y): return x["centre"].distance_to(home) > y["centre"].distance_to(home))
	var last: Dictionary = list.pop_back()
	for a in list:
		anchors.dev_break(a["id"], false)
		await h.wait(0.05)
	h.check("host: nine chains, not free", _EndGame.chains_broken() == 9 and not _EndGame.is_free(), _EndGame.state())
	var k = h.keeper()
	await h.teleport_tile(Vector2i(3, ceiling - 8))
	base.cool(h)
	share("last", last["id"])
	# ---- the client's drill breaks the last chain
	var started: bool = await h.until(func():
		base.cool(h)
		return cut.step != "idle", 120.0)
	var ck = _client_keeper(h)
	h.check("host: the client's keeper drilled the last anchor: free, the cutscene plays here", started and _EndGame.is_free() and last["broken"], [cut.step, _EndGame.state()])
	await h.until(func(): return cut.step == "dock", 20.0)
	await h.shot("host_docked")
	var id: String = await h.read_beat("host_beat", 20.0, false)
	h.check("host: the beat opens for the team", id == Cut.BEAT_ID, id)
	var done: bool = await h.until(func(): return cut.step == "done", 90.0)
	await h.frames(2)
	h.check("host: the cutscene ends; play resumes; the ship at the dome", done and not GameWorld.paused and ship.mode == "dome", [cut.step, GameWorld.paused, ship.mode])
	h.check("host: the lava rises", _RisingLava.state() == "rising", _RisingLava.state())
	share("rising", true)
	var into: bool = await h.until(func():
		base.cool(h)
		return base.rise.row < float(ceiling) - 2.0, 40.0)
	h.check("host: up through the ocean's ceiling into shaft A", into, base.rise.row)
	await h.shot("host_rising")
	var who: Array = []
	_EndGame.node().lair_entered.connect(func(pid): who.append(pid))
	share("dive", true)
	# ---- the client's keeper enters the lair
	var entered: bool = await h.until(func():
		base.cool(h)
		return _EndGame.is_lair_entered(), 60.0)
	h.check("host: the client's keeper entered the lair (its word, recorded here)", entered and ck != null and who == [ck.playerId], [_EndGame.state(), who])
	var row_at: float = base.rise.row
	await h.frames(3)
	h.check("host: the lava stops", _RisingLava.state() == "stopped", _RisingLava.state())
	var beat: String = await h.read_beat("host_lair_beat", 20.0, false)
	h.check("host: the boss_chamber beat", beat == "boss_chamber", beat)
	var fight: bool = await h.until(func(): return _Director.current() == "fight", 30.0)
	h.check("host: the fight starts", fight, _Director.current())
	await h.wait(3.0)
	h.check("host: the lava stays stopped through the fight", is_equal_approx(base.rise.row, row_at) and _RisingLava.state() == "stopped", [base.rise.row, row_at])
	await h.shot("host_fight")
	share("done", true)
	await host_wait_clients_left(h)
