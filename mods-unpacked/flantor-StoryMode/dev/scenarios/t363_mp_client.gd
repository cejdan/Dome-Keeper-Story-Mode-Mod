extends "res://mods-unpacked/flantor-StoryMode/dev/mp_scenario.gd"

# #363 (the End game 2.0 sweep), client half of the co-op run. This keeper
# breaks the last chain with its own drill (real input; the hits go to the
# host), plays its copy of the cutscene and reads the beat, sees the lava
# rise from the host's level, then dives to the lair's entry (dev teleport)
# and drills through the membrane (real input): it tells the host, the lava
# stops here too, the fight starts. Pair: t363_mp_host.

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
const LavaData = preload("res://mods-unpacked/flantor-StoryMode/data/lava.gd")
const Helpers365 = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t365_anchors.gd")
const TIMEOUT := 600


func boot() -> Dictionary:
	return {"netjoin": true}


func run(h) -> void:
	h.check("this is a client", not h.multiplayer.is_server())
	var last_id = await shared(h, "last", 240.0)
	if not h.check("host broke nine chains", last_id != null):
		return
	var anchors = _Anchors.find()
	var cut = _LastChain.find()
	var ship = _Ship.find()
	var rise = _RisingLava.find()
	var lava = Level.map.get_node("StoryLavaField")
	var ocean: Dictionary = Level.map.tileData.get_meta("story_ocean")
	var ceiling: int = int(ocean["ceiling"])
	var ch: Rect2i = Level.map.tileData.get_meta("story_boss_chamber")
	var gas = Level.map.get_node_or_null("StoryGasField")
	if gas != null:
		gas.freeze_toxin = true
	var k = h.keeper()
	var a365 = Helpers365.new()
	var cells: Array = []
	for y in range(ceiling, int(ocean["top"]) + 2):
		for x in range(int(ocean["x0"]) - 2, int(ocean["x1"]) + 3):
			cells.append(Vector2i(x, y))
	await h.reveal(cells)
	await h.wait(1.0)
	var last: Dictionary = {}
	for a in anchors.anchors:
		if a["id"] == int(last_id):
			last = a
	h.check("client: nine chains here too, the last one standing", _EndGame.chains_broken() == 9 and not last.is_empty() and not last["broken"], [_EndGame.state(), last_id])
	var spot: Dictionary = a365.stand_by(last)
	if not h.check("client: an open cell beside the last anchor", not spot.is_empty()):
		return
	await h.teleport_tile(spot["cell"])
	lava.set_heat_of(k, 0.0)
	await h.wait(0.5)
	var act: String = a365.dir_action(spot["dir"])
	h.down(act)
	var started: bool = await h.until(func():
		lava.set_heat_of(k, 0.0)
		return cut.step != "idle", 30.0)
	h.up(act)
	h.check("client: its drill broke the last chain (through the host): the cutscene plays here, live", started and cut.live and _EndGame.is_free(), [cut.step, _EndGame.state()])
	await h.until(func(): return cut.step == "carry", 15.0)
	await h.wait(0.5)
	await h.shot("client_carry")
	var id: String = await h.read_beat("client_beat", 30.0, false)
	h.check("client: the beat opens here, this player reads it", id == Cut.BEAT_ID, id)
	var done: bool = await h.until(func(): return cut.step == "done", 60.0)
	await h.frames(2)
	h.check("client: the cutscene ends here, the ship at the dome", done and not GameWorld.paused and ship.mode == "dome", [cut.step, GameWorld.paused, ship.mode])
	await shared(h, "rising", 30.0)
	var on: bool = await h.until(func(): return _RisingLava.state() == "rising" and lava.flood_active(), 10.0)
	h.check("client: the lava rises here (the host's level)", on, [_RisingLava.state(), rise.row])
	await shared(h, "dive", 60.0)
	await h.shot("client_rising")
	# ---- into the lair
	var c0 := Vector2i(ch.position.x + int(LavaData.BOSS_CHAMBER_ENTRY[0]), ch.position.y - 1)
	await h.reveal(range(ceiling, ch.end.y + 1).map(func(y): return Vector2i(c0.x, y)))
	await h.teleport_tile(c0 + Vector2i(0, -1))
	lava.set_heat_of(k, 0.0)
	h.down("ui_down")
	var t0: float = h.now()
	while h.now() - t0 < 25.0 and not _EndGame.is_lair_entered():
		await h.wait(0.05)
		lava.set_heat_of(k, 0.0)
	h.up("ui_down")
	h.check("client: its keeper drilled into the lair (real input); the host recorded it", _EndGame.is_lair_entered(), [_EndGame.state(), h.keeper_tile()])
	var stopped: bool = await h.until(func(): return _RisingLava.state() == "stopped", 5.0)
	h.check("client: the lava stops here too", stopped, _RisingLava.state())
	var beat: String = await h.read_beat("client_lair_beat", 20.0, false)
	h.check("client: the boss_chamber beat here", beat == "boss_chamber", beat)
	var fight: bool = await h.until(func(): return _Director.current() == "fight", 30.0)
	h.check("client: the fight starts here", fight, _Director.current())
	await h.wait(2.0)
	await h.shot("client_fight")
	await shared(h, "done", 60.0)
