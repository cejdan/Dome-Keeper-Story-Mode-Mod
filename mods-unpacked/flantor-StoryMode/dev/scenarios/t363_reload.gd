extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t363_full_run.gd"

# #363 (the End game 2.0 sweep): the saves t363_full_run makes, each loaded in
# a fresh process the way Continue does, and played on from there. Run with
# `-Timeout 900` (the TIMEOUT const is the parent's).
#
#   --slot=81 (default)  mid-rise: the lava is rising at the saved level and
#                        goes on rising; the cutscene doesn't play again; the
#                        ship stands at the dome; ten chains, the seal open; a
#                        suit death is still the too-late loss. Then into the
#                        lair by real input: the lava stops, the fight starts.
#   --slot=82            mid-climb in the maze: the maze stands at once, the
#                        flood stays drained, the chase runs again, the ship is
#                        locked; the keeper climbs on out and home by real
#                        input; the final dome battle starts.
#   (No slot 83: vanilla saves nothing while a wave is on, and the final dome
#   battle is one from its breath; `_mid_finale` stays for a save made some
#   other way: the battle starts again, played, won, boarded.)
#   --slot=84            won, before anyone boarded: the ship's hatch is open
#                        (the way home); with nothing pressed, a few seconds
#                        on, every keeper is taken aboard (#435: no replay of
#                        the thanks, which were over before the save): the
#                        lift-off, the saved ending.


var _row_at_load: float = INF


func boot() -> Dictionary:
	return {"load": int(_Story.user_arg("slot", "81")), "keeper": _Story.user_arg("keeper", "keeper1")}


func scenario_tag() -> String:
	return "t363_reload_%s" % _Story.user_arg("slot", "81")


func run(h) -> void:
	_t0 = h.now()
	if not await setup(h, false):
		return
	anchors = _Anchors.find()
	tents = _Ocean.find()
	ship = _Ship.find()
	cut = _LastChain.find()
	# The level right after the load (setup waits a second; the rise eases in).
	_row_at_load = rise.row
	var slot: int = int(_Story.user_arg("slot", "81"))
	h.check("loaded: ten chains broken, the ship at the dome, the cutscene over", _EndGame.chains_broken() == 10 and _EndGame.is_free() and ship != null and ship.mode == "dome" and _LastChain.is_done(),
		[_EndGame.state(), ship.mode if ship != null else null, _LastChain.is_done()])
	h.check("the seal is open (purple)", _LairSeal.is_open())
	await h.wait(2.0)
	h.check("the cutscene doesn't play again", cut.step in ["idle", "done"] and not GameWorld.paused, [cut.step, GameWorld.paused])
	match slot:
		81:
			await _mid_rise(h)
		82:
			await _mid_climb(h)
		83:
			await _mid_finale(h)
		84:
			await _won(h)


func _mid_rise(h) -> void:
	var saved: float = float(Data.ofOr(_RisingLava.ROW_KEY, -1.0))
	h.check("mid-rise: rising, at the saved level", _RisingLava.state() == "rising" and lava.flood_active() and absf(_row_at_load - saved) < 1.5, [_RisingLava.state(), _row_at_load, saved])
	h.check("a suit death is still the too-late loss", _RisingLava.ends_run())
	h.check("the tentacles at ten chains", _Ocean.chains_broken() == 10, _Ocean.chains_broken())
	h.check("the boss is not awake yet, nobody entered the lair", _Director.current() == "" and not _EndGame.is_lair_entered(), [_Director.current(), _EndGame.state()])
	var r0: float = rise.row
	await h.wait(3.0)
	cool(h)
	h.check("it goes on rising", rise.row < r0 - 0.3, [r0, rise.row])
	await report_shot(h, "R1_rising_after_load")
	unmute(["boss_chamber"])
	await into_the_lair(h)


func _mid_climb(h) -> void:
	h.check("loaded in the chase", _Director.current() == "chase", _Director.current())
	var up: bool = await h.until(func(): return _Maze.is_up(), 20.0)
	h.check("the maze stands after the load", up and maze.rigs.size() > 4 and maze.rigs.all(func(r): return r.extend >= 1.0), [maze.step, maze.rigs.size()])
	if not up:
		return
	await h.wait(1.0)
	await after_reveal_checks(h)
	await report_shot(h, "R2_maze_after_load")
	await climb_out(h)


func _mid_finale(h) -> void:
	h.check("loaded in the final dome battle", _Director.current() == "finale", _Director.current())
	var boss = _Director.instance()
	var fin_ok: bool = await h.until(func(): return boss.finale != null and is_instance_valid(boss.finale), 10.0)
	h.check("the battle starts again (the breath)", fin_ok and boss.finale.step in ["breath", "rumble"], boss.finale.step if fin_ok else null)
	h.check("the ship is locked", _Ship.phase() == "locked", _Ship.phase())
	await report_shot(h, "R3_finale_after_load")
	if not fin_ok:
		return
	var k = h.keeper()
	if not k.isInsideDome:
		await h.teleport_tile(Vector2i(0, -3), k)
		await h.wait(1.0)
	await take_station(h)
	await h.until(func(): return boss.finale.step != "breath", 15.0)
	var res: Dictionary = await play_finale(h, 60.0)
	h.note("final battle after the load (real input, 60 s)", res)
	if not res["won"] and not res["lost"]:
		await finish_finale_dev(h)
	var won: bool = await h.until(func(): return _Director.current() == "won", 60.0)
	h.check("won after the load", won, _Director.current())
	if won:
		await board_home(h)


func _won(h) -> void:
	h.check("loaded won", _Director.current() == "won", _Director.current())
	var home: bool = await h.until(func(): return _Ship.phase() == "home", 10.0)
	h.check("the ship is the way home after the load; nobody boarded", home and not Level.mode.is_ending(), [_Ship.phase(), Level.mode.is_ending()])
	h.check("no thanks again: the finale isn't rebuilt", _Director.instance().finale == null, _Director.instance().finale)
	await board_home(h)
