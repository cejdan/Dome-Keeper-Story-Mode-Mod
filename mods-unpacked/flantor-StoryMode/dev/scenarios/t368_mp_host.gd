extends "res://mods-unpacked/flantor-StoryMode/dev/mp_scenario.gd"

# #368: host half of the online check for the ship. The host breaks all ten
# chains (the last live): the ship leaves the ocean and stands at the dome on
# both. The host's keeper is out in the mine. The client's keeper walks to the
# hatch in the dome and holds the use key: the host takes its word (once)
# and, since #479, holds it aboard: the ship waits for the host's keeper too
# (no lift-off, no ending, the client's keeper hidden and out of play). Then
# the host's keeper boards (from the mine, through the API): play stops for
# everyone, the ship lifts off with the last one in, the doom ending plays
# (the end screen "You Saved Yourself" on each). Pair: t368_mp_client.

const EndGame = preload("res://mods-unpacked/flantor-StoryMode/endgame/end_game.gd")
static var _EndGame = EndGame  # calls go through this: lazy_preload makes const-preload calls slow
const Anchors = preload("res://mods-unpacked/flantor-StoryMode/map/chain_anchors.gd")
static var _Anchors = Anchors  # calls go through this: lazy_preload makes const-preload calls slow
const Ship = preload("res://mods-unpacked/flantor-StoryMode/endgame/ship.gd")
static var _Ship = Ship  # calls go through this: lazy_preload makes const-preload calls slow
const Endings = preload("res://mods-unpacked/flantor-StoryMode/data/endings.gd")
const TIMEOUT := 420


func boot() -> Dictionary:
	return {"loadout": true, "nethost": true}


func run(h) -> void:
	if not await host_start(h):
		return
	var ok: bool = await h.until(func(): return _Anchors.find() != null and _Ship.find() != null, 20.0)
	if not h.check("host: the anchors and the ship are built", ok):
		return
	h.mute_beats()
	var ship = _Ship.find()
	var anchors = _Anchors.find()
	h.disable_waves()
	h.check("host: the ship is in the ocean", ship.mode == "ocean", ship.mode)
	share("ready", true)
	# The client's keeper goes into the dome (a client can't share back).
	var k = h.keeper()
	var inside: bool = await h.until(func():
		for kk in Keepers.getAll():
			if kk != k and kk.getIsInsideDome() and kk.global_position.distance_to(Level.getDome("team1").global_position) < 60.0:
				return true
		return false, 90.0)
	h.check("host: the client's keeper is in the dome", inside)
	await h.wait(1.0)
	for a in anchors.anchors:
		if not a["broken"]:
			anchors.dev_break(a["id"], false)
			await h.wait(0.1)
	h.check("host: free", _EndGame.is_free(), _EndGame.state())
	var landed: bool = await h.until(func(): return ship.mode == "dome", 40.0)
	h.check("host: the ship stands at the dome (the last-chain cutscene, live)", landed and _Ship.events.any(func(e): return e["what"] == "landed" and e["live"]), _Ship.events)
	# The cutscene (#367) ends before play goes on.
	var LastChain = load("res://mods-unpacked/flantor-StoryMode/endgame/last_chain.gd")
	await h.until(func(): return LastChain.is_done() and not GameWorld.paused, 40.0)
	# The host's keeper out in the mine, far from the dome.
	k.teleport(Level.getDome("team1").global_position + Vector2(0, 24 * 12))
	h.snap_camera(k)
	share("landed", true)
	var client_pid: String = ""
	var ck = null
	for kk in Keepers.getAll():
		if kk != k:
			client_pid = kk.playerId
			ck = kk
	# #479: the client's keeper boards first: held aboard, the ship waits.
	var held: bool = await h.until(func(): return ship.aboard.has(client_pid), 120.0)
	h.check("host: the client's keeper boarded first: held aboard, no lift-off, no ending", held and ship.mode == "dome" and not Level.mode.is_ending()
		and not _Ship.events.any(func(e): return e["what"] == "lift_off"), [ship.aboard, ship.mode, _Ship.events])
	await h.wait(3.0)
	h.check("host: 3 s on the ship still waits for the host's keeper; the client's is hidden and out of play", ship.mode == "dome" and not Level.mode.is_ending()
		and ck != null and not ck.visible and ck.disabled, [ship.mode, ck.visible if ck else null, ck.disabled if ck else null])
	h.snap_camera(ck)
	await h.wait(0.3)
	await h.shot("host_waiting_at_hatch")
	h.snap_camera(k)
	h.check("host: its own keeper boards too (the last one in)", Level.mode.board_ship(k.playerId))
	var lifting: bool = await h.until(func(): return ship.mode == "lifting" or ship.mode == "gone", 10.0)
	var lift: Array = _Ship.events.filter(func(e): return e["what"] == "lift_off")
	h.check("host: everyone aboard: one lift-off, with the last one in", lifting and lift.size() == 1 and lift[0]["player"] == k.playerId, [lift, k.playerId])
	h.check("host: its own keeper never asked", not _Ship.events.any(func(e): return e["what"] == "board_asked"), _Ship.events)
	h.check("host: play stops for everyone (the host's keeper too, out in the mine)", Level.mode.is_ending(), Level.mode.is_ending())
	await h.wait(2.5)
	await h.shot("host_liftoff")
	# #433: the flee ending's scene plays here too, the host's camera (its keeper
	# out in the mine) up on the surface.
	var HorrorRises = load("res://mods-unpacked/flantor-StoryMode/endings/horror_rises.gd")
	var risen: bool = await h.until(func(): return HorrorRises.events.any(func(e): return e["what"] == "eye_open"), 30.0)
	await h.wait(1.0)
	await h.shot("host_horror_risen")
	var cam = Level.viewports.getPlayerCam(k.playerId)
	var off: Vector2 = cam.global_position - Level.getDome("team1").global_position if cam != null else Vector2.INF
	h.check("host: the lava broke through and the horror burst out; the host's camera on the surface", risen and load("res://mods-unpacked/flantor-StoryMode/endgame/surface_breach.gd").phase_now() != "" and absf(off.x) < 200.0 and off.y < 0.0, [risen, off])
	var panel: bool = await h.until(func(): return Level.stage.endingPanel != null, 90.0)
	await h.wait(1.0)
	await h.shot("host_end_screen")
	h.check("host: the doom ending's end screen", panel and GameWorld.won and Level.stage.endingPanel.titleLabel.text == Endings.DOOM_TITLE, [GameWorld.won, Level.stage.endingPanel.titleLabel.text if panel else null])
	h.check("host: one end screen", Level.mode.end_screens == 1, Level.mode.end_screens)
	share("done", true)
	await host_wait_clients_left(h)
