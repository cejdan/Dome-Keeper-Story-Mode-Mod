extends "res://mods-unpacked/flantor-StoryMode/dev/mp_scenario.gd"

# #479: host half. As t368_mp_host, but the client's keeper dies in the
# rising lava's run (its suit death reported to the host, the real route,
# RisingLava.lost_in_lava): the run goes on, that keeper is gone, and the
# host's keeper, the last one living, boards: the doom ending, a win, on
# both. Pair: t479_mp_died_client.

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
	# #479: the client's keeper dies in the lava (the client reports it): the run goes on.
	var died: bool = await h.until(func(): return Level.mode.escape_dead().has(client_pid), 120.0)
	await h.wait(3.0)
	h.check("host: the client's keeper died: the run goes on, it is gone", died and not Level.mode.is_ending() and ship.mode == "dome" and ck != null and not ck.visible and ck.disabled,
		[Level.mode.escape_dead(), Level.mode.is_ending(), ship.mode, ck.visible if ck else null])
	h.check("host: the death is in Data (team1.story.escapedead)", str(Data.ofOr("team1.story.escapedead", "")) == client_pid, Data.ofOr("team1.story.escapedead", ""))
	share("died_seen", true)
	# A load's view of it (the keeper back, alive, escapedead in Data): the
	# instance makes it dead again on its own, quietly (Storymode._check_dead).
	Level.mode._gone.clear()
	Level.mode._dead_seen.clear()
	ck.visible = true
	ck.disabled = false
	var again: bool = await h.until(func(): return not ck.visible and ck.disabled, 4.0)
	h.check("host: as after a load, escapedead makes the keeper dead again (no moment)", again and Level.mode.too_late_shown.size() == 1, [ck.visible, ck.disabled, Level.mode.too_late_shown])
	await h.wait(3.0)
	h.check("host: its keeper, the last one living, boards", Level.mode.board_ship(k.playerId))
	var lifting: bool = await h.until(func(): return ship.mode == "lifting" or ship.mode == "gone", 10.0)
	var lift: Array = _Ship.events.filter(func(e): return e["what"] == "lift_off")
	h.check("host: the living aboard: one lift-off, the dead keeper not shown", lifting and lift.size() == 1 and lift[0]["player"] == k.playerId and not ck.visible, [lift, k.playerId])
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
