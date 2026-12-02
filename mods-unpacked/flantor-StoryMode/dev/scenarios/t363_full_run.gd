extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# #363 (the End game 2.0 sweep): the whole end-game sequence in one run, on a
# real generated map (huge, seed 12345, the Engineer by default; `-Extra
# "--keeper=keeper2|3|4"`, keeper4 only through the dev harness).
#
#   1. the ten chain anchors, each broken by the keeper's own drill (real
#      input, pushing into it);
#   2. the last one starts the last-chain cutscene: the ship comes forward out
#      of the cave backdrop, is carried to the dome and set down, the beat is
#      read, play resumes;
#   3. the lava rises (live, from the ocean) up the dug way home;
#   4. into the lair by real input (drilling through the purple membrane):
#      the lava holds, the boss_chamber beat, the fight;
#   5. Velle's body dies: the velle_dead beat, the maze's reveal (the flood
#      drains), the maze;
#   6. the climb out through the maze with the chase behind (the t370 bot, real
#      input), up the shaft and home;
#   7. the final dome battle played at the laser by real input (the t171 bot;
#      a dev kill only if it hasn't won after FINALE_REAL_S);
#   8. won: the ship's hatch opens; the keeper walks to it and holds the use
#      key (real input); the lift-off; the saved ending's cards; the end
#      screen; a won run.
#
# Dev shortcuts, where real input is impractical: the gear (boss_dev), the
# way down dug (t370's ROUTE, `dig_clean`), the ocean revealed, a teleport to
# a cell beside each anchor and to the lair's entry (the dive through the
# ocean), the keeper's heat cooled while it works in the lava, Velle's body
# killed with bombs (t370 `kill_velle`), the station entered with `useHit`.
# Saves (for t363_reload): slot 81 mid-rise, slot 82 mid-climb in the maze,
# slot 83 mid final battle.
# Shots also go to ..\playtest_out\sweep_report\ (the sweep's report).

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const MazeData = preload("res://mods-unpacked/flantor-StoryMode/data/maze.gd")
const Maze = preload("res://mods-unpacked/flantor-StoryMode/endgame/maze.gd")
static var _Maze = Maze  # calls go through this: lazy_preload makes const-preload calls slow
const Director = preload("res://mods-unpacked/flantor-StoryMode/boss/boss_director.gd")
static var _Director = Director  # calls go through this: lazy_preload makes const-preload calls slow
const Ship = preload("res://mods-unpacked/flantor-StoryMode/endgame/ship.gd")
static var _Ship = Ship  # calls go through this: lazy_preload makes const-preload calls slow
const LavaData = preload("res://mods-unpacked/flantor-StoryMode/data/lava.gd")
const Bot = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t370_bot.gd")
const RisingLava = preload("res://mods-unpacked/flantor-StoryMode/endgame/rising_lava.gd")
static var _RisingLava = RisingLava  # calls go through this: lazy_preload makes const-preload calls slow
const EndGame = preload("res://mods-unpacked/flantor-StoryMode/endgame/end_game.gd")
static var _EndGame = EndGame  # calls go through this: lazy_preload makes const-preload calls slow
const Base370 = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t370_maze.gd")
const Anchors = preload("res://mods-unpacked/flantor-StoryMode/map/chain_anchors.gd")
static var _Anchors = Anchors  # calls go through this: lazy_preload makes const-preload calls slow
const Ocean = preload("res://mods-unpacked/flantor-StoryMode/map/ocean_tentacles.gd")
static var _Ocean = Ocean  # calls go through this: lazy_preload makes const-preload calls slow
const LastChain = preload("res://mods-unpacked/flantor-StoryMode/endgame/last_chain.gd")
static var _LastChain = LastChain  # calls go through this: lazy_preload makes const-preload calls slow
const LairSeal = preload("res://mods-unpacked/flantor-StoryMode/endgame/lair_seal.gd")
static var _LairSeal = LairSeal  # calls go through this: lazy_preload makes const-preload calls slow
const Cut = preload("res://mods-unpacked/flantor-StoryMode/data/last_chain.gd")
const StoryBeats = preload("res://mods-unpacked/flantor-StoryMode/beats/story_beats.gd")
static var _StoryBeats = StoryBeats  # calls go through this: lazy_preload makes const-preload calls slow
const Endings = preload("res://mods-unpacked/flantor-StoryMode/data/endings.gd")
const Boss = preload("res://mods-unpacked/flantor-StoryMode/data/boss.gd")
const Helpers365 = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t365_anchors.gd")
const TIMEOUT := 1500
const SLOT_RISE := 81
const SLOT_CLIMB := 82
const SLOT_FINALE := 83
const SLOT_WON := 84
const FINALE_REAL_S := 240.0
const REPORT_DIR := "sweep_report"

var b                       # the t370 scenario, for its helpers (the way down, Velle, the maze checks)
var maze
var ch: Rect2i
var lava
var rise
var ocean: Dictionary
var ceiling: int = 0
var top: int = 0
var anchors
var tents
var ship
var cut
var a365
var _held: Dictionary = {}
var _t0: float = 0.0
var timeline: Array = []      # [seconds, what]


func boot() -> Dictionary:
	return {"seed": 12345, "keeper": _Story.user_arg("keeper", "keeper1")}


func mark(h, what: String, data = null) -> void:
	timeline.append([snappedf(h.now() - _t0, 0.1), what])
	h.note("STEP " + what, data)


# A shot, also copied into the sweep report's folder.
func report_shot(h, label: String) -> void:
	var file: String = await h.shot(label)
	copy_to_report(h, file)


# Copies a shot (its file name in this run's folder) into the sweep report's folder.
func copy_to_report(h, file: String) -> void:
	if file == "" or h.out_dir == "":
		return
	var dest: String = h.out_dir.get_base_dir().path_join(REPORT_DIR)
	DirAccess.make_dir_recursive_absolute(dest)
	var kid: String = h.keeper().techId if h.keeper() != null else "k"
	DirAccess.copy_absolute(h.out_dir.path_join(file), dest.path_join("%s_%s_%s" % [scenario_tag(), kid, file]))


func scenario_tag() -> String:
	return "t363"


func save_path(slot: int) -> String:
	return "user://singleplayer/savegame_%d.json" % slot


# Saves `slot` and checks the file was written (vanilla quietly skips an
# `immediate` save while a wave is on).
func save_checked(h, slot: int, what: String) -> bool:
	var t0: int = Time.get_unix_time_from_system()
	await SaveGame.saveGame("singleplayer", slot, true)
	await h.wait(1.0)
	var ok: bool = FileAccess.file_exists(save_path(slot)) and FileAccess.get_modified_time(save_path(slot)) >= t0 - 1
	h.check("saved slot %d (%s)" % [slot, what], ok, save_path(slot))
	return ok


func unmute(ids: Array) -> void:
	var played: Array = Array(str(Data.ofOr(_StoryBeats.PLAYED, "")).split(",", false))
	for id in ids:
		played.erase(id)
	Data.apply(_StoryBeats.PLAYED, ",".join(PackedStringArray(played)))


# --- t370's helpers, through an instance of it -----------------------------------------

func setup(h, gear: bool = true) -> bool:
	b = Base370.new()
	if not await b.setup(h, gear):
		return false
	lava = b.lava
	rise = b.rise
	ocean = b.ocean
	ceiling = b.ceiling
	top = b.top
	maze = _Maze.find()
	ch = Level.map.tileData.get_meta("story_boss_chamber")
	b.maze = maze
	b.ch = ch
	return true


func cool(h) -> void:
	b.cool(h)


func dig_route(h) -> void:
	await b.dig_route(h)
	# dig_room leaves metal (only the Suit Blaster breaks it) in the shafts,
	# which a player would have blasted: break it the blaster's way (t370's
	# way home flew round it, ~85 s up shaft A with the chase grabbing).
	var cells: Array = []
	for r in Base370.ROUTE:
		for y in range(r[0].y, r[1].y + 1):
			for x in range(r[0].x, r[1].x + 1):
				cells.append(Vector2i(x, y))
	await h.frames(5)
	var left: int = load("res://mods-unpacked/flantor-StoryMode/dev/boss_dev.gd").carve_leftovers(cells)
	await h.wait(0.5)
	h.note("metal and specials left in the dug way, broken", left)


func kill_velle(h) -> void:
	await b.kill_velle(h)


func after_reveal_checks(h) -> void:
	await b.after_reveal_checks(h)


func overview(h, label: String, zoom: float = 0.55) -> void:
	await b.overview(h, label, zoom)


func run(h) -> void:
	_t0 = h.now()
	if not await setup(h):
		return
	anchors = _Anchors.find()
	tents = _Ocean.find()
	ship = _Ship.find()
	cut = _LastChain.find()
	maze = _Maze.find()
	ch = Level.map.tileData.get_meta("story_boss_chamber")
	a365 = Helpers365.new()
	a365.lava = lava
	a365.anchors = anchors
	a365.tents = tents
	if not h.check("the run has every end-game piece", anchors != null and tents != null and ship != null and cut != null and maze != null and rise != null,
		[anchors, tents, ship, cut, maze, rise]):
		return
	var k = h.keeper()
	unmute([Cut.BEAT_ID, "boss_chamber", MazeData.BEAT_ID])
	h.check("at the start: nothing broken, the ship far back in the ocean, the seal shut", _EndGame.chains_broken() == 0 and ship.mode == "ocean" and not _LairSeal.is_open(), [_EndGame.state(), ship.mode])
	# The way down (dev: dug), the ocean seen (dev: revealed).
	await dig_route(h)
	await a365.reveal_ocean(h)
	mark(h, "way down dug, ocean revealed")
	await break_anchors(h)
	if not _EndGame.is_free():
		return
	await cutscene(h)
	if not await rising(h):
		return
	if not await into_the_lair(h):
		return
	if not await the_maze(h):
		return
	if not await climb_out(h):
		return
	if not await final_battle(h):
		return
	await board_home(h)
	h.note("timeline", timeline)


# ---- 1. the anchors -----------------------------------------------------------------

func break_anchors(h) -> void:
	var k = h.keeper()
	var home: Vector2 = ship.to_global(ship.ocean_home)
	var order: Array = anchors.anchors.duplicate()
	# The one nearest the ship last (as t367: the cutscene's coil is right there).
	order.sort_custom(func(x, y): return x["centre"].distance_to(home) > y["centre"].distance_to(home))
	var drilled: int = 0
	var fallback: Array = []
	var shares: Array = [tents.rigs[0].target_share]
	for i in order.size():
		var a: Dictionary = order[i]
		var spot: Dictionary = a365.stand_by(a)
		var last: bool = i == order.size() - 1
		if spot.is_empty():
			fallback.append([a["id"], "no open cell beside it"])
			if not last:
				anchors.dev_break(a["id"], true)
				await h.wait(0.5)
				continue
		await h.teleport_tile(spot["cell"])
		tents.refresh_near()
		cool(h)
		await h.wait(0.3)
		if last:
			h.snap_camera()
			await h.wait(0.5)
			await report_shot(h, "01_before_last_anchor")
		var act: String = a365.dir_action(spot["dir"])
		var t0: float = h.now()
		h.down(act)
		var broke: bool = false
		if last:
			# The break itself, in a burst, then the cutscene takes over.
			while h.now() - t0 < 25.0 and not a["broken"]:
				cool(h)
				await h.wait(0.05)
			broke = a["broken"]
		else:
			broke = await h.until(func():
				cool(h)
				return a["broken"], 25.0)
		h.up(act)
		if broke:
			drilled += 1
		else:
			fallback.append([a["id"], "drill took over 25 s"])
			if last:
				anchors.dev_break(a["id"], true)
			else:
				await a365.hit_break(h, a)
		shares.append(tents.rigs[0].target_share)
		if i == 4:
			await h.wait(0.6)
			await report_shot(h, "00_half_the_chains")
	var rising_wake: bool = true
	for i in range(1, shares.size() - 1):
		rising_wake = rising_wake and shares[i] >= shares[i - 1]
	h.check("all ten anchors broken by the keeper's drill (real input)", drilled == 10 and fallback.is_empty(), {"drilled": drilled, "fallback": fallback})
	h.check("ten chains: the end-game state is free", _EndGame.chains_broken() == 10 and _EndGame.is_free(), _EndGame.state())
	h.check("the tentacles woke a step with each chain", rising_wake, shares)
	mark(h, "ten anchors broken", {"drilled": drilled, "fallback": fallback})


# ---- 2. the cutscene --------------------------------------------------------------------

func cutscene(h) -> void:
	var steps: Array = []
	cut.step_changed.connect(func(s): steps.append(s))
	var started: bool = await h.until(func(): return cut.step != "idle", 3.0)
	h.check("the last chain starts the cutscene: play freezes, the ship is taken over", started and GameWorld.paused and ship.mode in ["carried", "forward"], [cut.step, ship.mode, GameWorld.paused])
	await h.wait(0.4)
	await report_shot(h, "02_last_chain_breaks")
	await h.until(func(): return cut.step == "carry", 12.0)
	await h.wait(0.6)
	await report_shot(h, "03_ship_carried_to_the_dome")
	await h.until(func(): return cut.step == "dock", 12.0)
	await h.wait(0.4)
	h.check("the ship is set down by the dome, live", ship.mode == "dome" and _Ship.is_landed(), ship.mode)
	await report_shot(h, "04_ship_docked")
	var id: String = await h.read_beat("cut_beat", 15.0)
	h.check("the cutscene's beat plays over the docked ship", id == Cut.BEAT_ID, id)
	var done: bool = await h.until(func(): return cut.step == "done", 12.0)
	await h.frames(2)
	h.check("the cutscene ends: play resumes", done and not GameWorld.paused and _LastChain.is_done(), [cut.step, GameWorld.paused])
	h.check("every step played, in order", steps == ["rise", "crack", "burst", "carry", "set", "mend", "release", "dock", "beat", "return", "done"] or steps.slice(-11) == ["rise", "crack", "burst", "carry", "set", "mend", "release", "dock", "beat", "return", "done"], steps)
	mark(h, "cutscene done", steps)


# ---- 3. the rise ------------------------------------------------------------------------

func rising(h) -> bool:
	var k = h.keeper()
	await h.frames(3)
	var ok: bool = h.check("the lava rises once play resumes (live, from the ocean)", _RisingLava.state() == "rising" and _RisingLava.ends_run(), [_RisingLava.state(), rise.row, top])
	h.check("the seal is open (purple)", _LairSeal.is_open())
	if not ok:
		return false
	# Watch it come up the dug way home, from shaft A.
	await h.teleport_tile(Vector2i(3, ceiling - 9), k)
	var cam = Level.viewports.getPlayerCam(k.playerId)
	cam.targetOffset = Vector2(0, 120)
	h.snap_camera(k)
	var up: bool = await h.until(func():
		cool(h)
		return rise.row < float(ceiling) - 2.0, 40.0)
	await report_shot(h, "05_lava_rising_into_the_shaft")
	cam.targetOffset = Vector2.ZERO
	h.check("it comes up through the ocean's ceiling into the way home", up, [rise.row, ceiling])
	await save_checked(h, SLOT_RISE, "mid-rise")
	h.note("saved slot %d mid-rise" % SLOT_RISE, {"row": rise.row, "state": _RisingLava.state()})
	mark(h, "rising, saved slot %d" % SLOT_RISE, rise.row)
	return true


# ---- 4. into the lair ------------------------------------------------------------------

func into_the_lair(h) -> bool:
	var k = h.keeper()
	var c0 := Vector2i(ch.position.x + int(LavaData.BOSS_CHAMBER_ENTRY[0]), ch.position.y - 1)
	await h.reveal(range(ceiling, ch.end.y + 1).map(func(y): return Vector2i(c0.x, y)))
	# The dive through the ocean: a teleport over the entry (dev); then drilled
	# through by real input.
	await h.teleport_tile(c0 + Vector2i(0, -1), k)
	cool(h)
	h.down("ui_down")
	var t0: float = h.now()
	while h.now() - t0 < 20.0 and not _EndGame.is_lair_entered():
		await h.wait(0.05)
		cool(h)
	h.up("ui_down")
	var row_at: float = rise.row
	h.check("into the lair by real input, through the purple membrane", _EndGame.is_lair_entered(), [_EndGame.state(), h.keeper_tile()])
	await h.frames(2)
	h.check("entering the lair stops the lava (held, not drained)", _RisingLava.state() == "stopped" and lava.flood_active(), [_RisingLava.state(), lava.flood_stats()])
	var id: String = await h.read_beat("lair_beat", 15.0, false)
	h.check("the boss_chamber beat", id == "boss_chamber", id)
	var fight: bool = await h.until(func(): return _Director.current() == "fight", 15.0)
	if not h.check("the fight starts", fight, _Director.current()):
		return false
	await h.wait(2.0)
	await report_shot(h, "06_in_the_lair_the_fight")
	h.check("the lava stays where it stopped", is_equal_approx(rise.row, row_at) and _RisingLava.state() == "stopped", [rise.row, row_at])
	mark(h, "lair entered, fight")
	return true


# ---- 5. Velle, the beat, the maze -------------------------------------------------------

func the_maze(h) -> bool:
	var boss = _Director.instance()
	await kill_velle(h)
	var chasing: bool = await h.until(func(): return _Director.current() == "chase", 12.0)
	if not h.check("Velle's body dies: the boss state is the chase", chasing, _Director.current()):
		return false
	var beat: bool = await h.until(func(): return h.beat_box() != null, 8.0)
	h.check("the velle_dead beat opens; the chase holds", beat and _Maze.state() == "beat" and boss.chase.held, [_Maze.state(), boss.chase.held])
	var id: String = await h.read_beat("velle_dead_beat", 15.0, false)
	h.check("it was the velle_dead beat", id == MazeData.BEAT_ID, id)
	var revealing: bool = await h.until(func(): return maze.step == "reveal", 4.0)
	h.check("then the reveal (play frozen)", revealing and GameWorld.paused, [maze.step, GameWorld.paused])
	await h.until(func(): return maze.rt >= 2.3, 4.0)
	await report_shot(h, "07_maze_reveal")
	var up: bool = await h.until(func(): return _Maze.is_up(), 15.0)
	if not h.check("the maze stands", up and _Maze.state() == "up", [maze.step, _Maze.state()]):
		return false
	await h.frames(2)
	h.check("play resumes", not GameWorld.paused)
	await after_reveal_checks(h)
	await overview(h, "maze_overview")
	for f in DirAccess.get_files_at(h.out_dir):
		if f.ends_with("_maze_overview.png"):
			copy_to_report(h, f)
	mark(h, "maze up")
	return true


# ---- 6. the climb -----------------------------------------------------------------------

func climb_out(h) -> bool:
	var k = h.keeper()
	var boss = _Director.instance()
	var bot = Bot.new()
	bot.setup(h, k, maze, Vector2i(3, ceiling - 1))
	var t0: float = h.now()
	var unix0: int = Time.get_unix_time_from_system()
	var shots: Dictionary = {}
	var res: Dictionary = await bot.run_route(func(stage: String, frac: float):
		cool(h)
		if boss.health.hearts() <= 2:
			boss.health.refill()
		if not shots.has(stage) and stage in ["mid", "top"]:
			shots[stage] = true
			h.call_deferred("note", "climb at " + stage, {"gap": snappedf(boss.chase.gap, 1.0)})
			h.call_deferred("shot", "08_maze_climb_" + stage)
		if stage == "mid" and not shots.has("saved"):
			shots["saved"] = true
			SaveGame.saveGame("singleplayer", SLOT_CLIMB, true)
			h.call_deferred("note", "saved slot %d mid-climb" % SLOT_CLIMB)
		, 200.0)
	h.note("climb", res)
	await h.frames(3)
	for f in DirAccess.get_files_at(h.out_dir):
		if f.contains("_08_maze_climb_"):
			copy_to_report(h, f)
	h.check("%s climbs out of the lair and up through the maze by real input" % k.techId, res["reached"], res)
	h.check("the chase hunts it through the maze", float(boss.chase.heads[0]) > 200.0, [boss.chase.heads, boss.chase.gap])
	h.check("saved mid-climb (slot %d)" % SLOT_CLIMB, shots.has("saved") and FileAccess.file_exists(save_path(SLOT_CLIMB)) and FileAccess.get_modified_time(save_path(SLOT_CLIMB)) >= unix0 - 1, save_path(SLOT_CLIMB))
	if not res["reached"]:
		h.snap_camera(k)
		await h.wait(0.3)
		await report_shot(h, "08_climb_stuck")
		return false
	var home: bool = await bot.fly_home(func():
		cool(h)
		if boss.health.hearts() <= 2:
			boss.health.refill(), 90.0)
	h.note("fly home", {"log": bot.log, "seconds": snappedf(h.now() - t0, 0.1), "hits": boss.chase.hits})
	h.check("home in the dome (real input)", home, h.keeper_tile())
	var finale: bool = await h.until(func(): return _Director.current() == "finale", 10.0)
	h.check("the final dome battle starts", finale, _Director.current())
	mark(h, "climbed out, home", {"seconds": snappedf(h.now() - t0, 0.1), "hits": boss.chase.hits})
	return home and finale


# ---- 7. the final dome battle ---------------------------------------------------------

func _station(node: Node):
	for c in node.get_children():
		if c is DomeStation:
			return c
		var s = _station(c)
		if s != null:
			return s
	return null


func _hold(h, action: String, on: bool, force: bool = false) -> void:
	if on and (force or not _held.get(action, false)):
		if force:
			h.up(action)
		h.down(action)
	elif not on and _held.get(action, false):
		h.up(action)
	_held[action] = on


func _aim_point(m) -> Vector2:
	var box = m.get_node_or_null("HitboxDefault")
	return m.to_global(box.position) if box != null else m.global_position


func take_station(h) -> bool:
	var k = h.keeper()
	var st = _station(Level.getDome("team1"))
	if st == null:
		return false
	st.useHit(k)
	var fin = _Director.instance().finale
	for i in 14:
		await h.wait(0.5)
		if k.isInsideStation and (fin == null or fin.activity() == "battle"):
			break
		await h.press("ui_left")
	return k.isInsideStation


# Plays the battle at the laser by real input (the t171 bot) until it is won,
# lost or `limit` seconds are up. `save_slot` >= 0: saves once in round 2.
func play_finale(h, limit: float, save_slot: int = -1) -> Dictionary:
	var boss = _Director.instance()
	var fin = boss.finale
	var st = _station(Level.getDome("team1"))
	var gun = st.getControlledWeapons()[0] if st != null and not st.getControlledWeapons().is_empty() else null
	var t0: float = h.now()
	var saved: bool = false
	var shot_at: float = 20.0
	while h.now() - t0 < limit and gun != null:
		await h.frames(2)
		if GameWorld.lost or _Director.current() == "lost" or fin.step in ["allies", "thanks", "done"]:
			break
		if save_slot >= 0 and not saved and fin.step == "round2":
			saved = true
			SaveGame.saveGame("singleplayer", save_slot, true)
			h.note("saved slot %d in the final battle" % save_slot, fin.step)
		var origin: Vector2 = gun.global_position
		var aim: Vector2 = Vector2.UP.rotated(gun.global_rotation)
		var best = null
		var best_a: float = 99.0
		for m in fin.alive:
			if not is_instance_valid(m) or m.dead or m.invulnerable:
				continue
			var a: float = aim.angle_to(_aim_point(m) - origin)
			if m.get("great") == true and m.gaze_t >= 0.0 and m.gaze_t < Boss.FINALE_GAZE_CHARGE:
				best = m
				best_a = a
				break
			if absf(a) < absf(best_a):
				best = m
				best_a = a
		if best == null:
			_hold(h, "ui_left", false)
			_hold(h, "ui_right", false)
			_hold(h, "dome1_fire", false)
		else:
			var off: float = absf(best_a) * origin.distance_to(_aim_point(best))
			_hold(h, "ui_right", best_a > 0.0 and off > 4.0)
			_hold(h, "ui_left", best_a < 0.0 and off > 4.0)
			_hold(h, "dome1_fire", off < 14.0)
		if h.now() - t0 > shot_at:
			shot_at += 60.0
			await report_shot(h, "09_final_battle_%03ds" % int(h.now() - t0))
	for a: String in ["ui_left", "ui_right", "dome1_fire"]:
		_hold(h, a, false)
	return {"won": fin.step in ["allies", "thanks", "done"], "lost": GameWorld.lost or _Director.current() == "lost", "step": fin.step,
		"seconds": snappedf(h.now() - t0, 0.1), "dome health": snappedf(float(Data.of("team1.dome.health")), 1.0), "saved": saved}


# The rest of the battle by dev kills (every monster that can be hit).
func finish_finale_dev(h) -> void:
	var fin = _Director.instance().finale
	var t0: float = h.now()
	while not fin.step in ["allies", "thanks", "done"] and h.now() - t0 < 150.0 and not GameWorld.lost:
		for m in fin.alive:
			if is_instance_valid(m) and not m.dead and not m.invulnerable:
				m.hit("laser", 999999.0, 0.0)
		await h.wait(0.5)


func final_battle(h) -> bool:
	var k = h.keeper()
	h.check("during the final battle the ship is locked", _Ship.phase() == "locked", _Ship.phase())
	# Vanilla saves nothing while a wave is on (SaveGame.saveGame, `immediate`),
	# and the final battle is a wave from its breath on: no save in it. (A
	# run quit here continues from its last save, the chase: slot 82.)
	var t_save: int = Time.get_unix_time_from_system()
	await SaveGame.saveGame("singleplayer", SLOT_FINALE, true)
	await h.wait(1.0)
	var wrote: bool = FileAccess.file_exists(save_path(SLOT_FINALE)) and FileAccess.get_modified_time(save_path(SLOT_FINALE)) >= t_save - 1
	h.check("no save during the final battle (vanilla: a wave is on)", not wrote and bool(Data.of("team1.monsters.wavepresent")), [wrote, Data.of("team1.monsters.wavepresent")])
	var at: bool = await take_station(h)
	h.check("the keeper takes the dome's laser", at, k.isInsideStation)
	var fin = _Director.instance().finale
	await h.until(func(): return fin.step != "breath", 15.0)
	h.check("that ends the breath: the bells", fin.step != "breath" and fin.bells_by == "battle", [fin.step, fin.bells_by])
	var res: Dictionary = await play_finale(h, FINALE_REAL_S)
	h.note("final battle at the laser (real input)", res)
	if not res["won"] and not res["lost"]:
		h.note("not won after %d s of real play: the rest by dev kills" % int(FINALE_REAL_S), res)
		await finish_finale_dev(h)
	h.check("the final battle is won", fin.step in ["allies", "thanks", "done"] and not GameWorld.lost, [fin.step, GameWorld.lost])
	await h.wait(2.0)
	await report_shot(h, "10_battle_won_allies")
	var won: bool = await h.until(func(): return _Director.current() == "won", 60.0)
	h.check("the boss state is `won`", won, _Director.current())
	await save_checked(h, SLOT_WON, "won, before boarding")
	mark(h, "final battle won", res)
	return won


# ---- 8. home ------------------------------------------------------------------------------

func dome():
	return Level.getDome("team1")


func board_home(h) -> void:
	var k = h.keeper()
	var home: bool = await h.until(func(): return _Ship.phase() == "home" and ship.tube_ext > 0.95, 6.0)
	h.check("won: the ship's hatch opens (the way home)", home and _Ship.board_kind() == "saved", [_Ship.phase(), ship.tube_ext])
	h.check("the run waits for a keeper to board", not Level.mode.is_ending())
	# Out of the station by real input: cancel leaves the battle for the
	# console's menu, cancel again leaves the menu.
	for i in 4:
		if not k.isInsideStation:
			break
		await h.press("ui_cancel")
		await h.wait(0.8)
	h.check("the keeper leaves the station (real input)", not k.isInsideStation and not GameWorld.paused, [k.isInsideStation, GameWorld.paused])
	await h.wait(0.5)
	var got: bool = await _walk_to_hatch(h, k)
	h.check("the keeper walks to the hatch (real input): it has the use focus", got, str(k.focussedUsable))
	await report_shot(h, "11_at_the_hatch")
	h.down("ui_select")
	var lifting: bool = await h.until(func(): return ship.mode == "lifting", 4.0)
	h.up("ui_select")
	h.check("holding the use key boards: the lift-off", lifting, ship.mode)
	await h.until(func(): return ship._lift_t >= 3.4, 6.0)
	await report_shot(h, "12_liftoff")
	await h.until(func(): return ship.mode == "gone", 8.0)
	var ed = Level.mode.get_node_or_null("StoryEndings")
	await h.until(func(): return ed != null and ed.last_step == "cards", 6.0)
	var seen: Array = []
	var t_end: float = h.now() + 50.0
	while h.now() < t_end and ed.last_step == "cards":
		var box = h.beat_box()
		if box != null and box.get("cards") != null and box.current_card() != "" and not seen.has(box.current_card()):
			await h.wait(1.0)
			seen.append(box.current_card())
			if seen.size() == 1:
				await report_shot(h, "13_saved_ending_card")
		await h.wait(0.2)
	h.check("the saved ending's cards", seen == Endings.SAVED_CARDS, seen)
	await h.until(func(): return Level.stage.endingPanel != null, 15.0)
	await h.wait(3.0)
	var panel = Level.stage.endingPanel
	await report_shot(h, "14_end_screen_saved")
	h.check("the end screen reads \"%s\"; the run is won" % Endings.SAVED_TITLE, panel != null and panel.titleLabel.text == Endings.SAVED_TITLE and GameWorld.won, panel.titleLabel.text if panel != null else null)
	mark(h, "saved ending")


func _walk_to_hatch(h, k) -> bool:
	if not k.isInsideDome:
		k.teleport(dome().global_position + Vector2(10, -12))
	await h.wait(0.5)
	h.down("ui_left")
	var t_end: float = h.now() + 6.0
	var ok: bool = false
	while h.now() < t_end:
		await h.frames(1)
		if ship.can_focus(k) and k.focussedUsable == ship._usable:
			ok = true
			break
	h.up("ui_left")
	await h.wait(0.4)
	return ok and k.focussedUsable == ship._usable
