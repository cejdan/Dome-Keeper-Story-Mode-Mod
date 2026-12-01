extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# #370: after the boss, a beat, then the tentacle-maze chase. Huge map, seed
# 12345, the chains broken quietly, the t369 way up dug from the ocean's
# ceiling to the dome (shaft A over the ocean). The rise starts and is held 10
# rows up shaft A; the keeper drills into the lair by real input (the rise
# stops there), Velle is killed quickly. Then:
#   the beat: the [DRAFT] beat plays (the chase holds, nothing moves);
#   the reveal: play frozen, the camera pulls up over the ocean, the held flood
#     line drains down shaft A and is gone, the ocean sinks to a pool over the
#     entries, the great tentacles slump, the maze bursts out bottom first
#     (bursts), a roar, the camera comes back;
#   the maze: up; the lava pool at its level and nothing over it; every maze
#     tentacle is in the ocean (none in the mine); the ship is still locked;
#     an overview of the whole maze; the chase sets off after its head start;
#   the climb: the keeper climbs out of the lair and up through the maze by
#     real input (`-Extra "--keeper=keeper2|3|4"`; keeper4 only through the dev
#     harness), with the chase behind it, out through shaft A and home; the
#     final dome battle starts.
# `--overview` stops after the overview; `--save` saves slot 70 mid-climb for
# t370_reload.

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const MazeData = preload("res://mods-unpacked/flantor-StoryMode/data/maze.gd")
const MazeGen = preload("res://mods-unpacked/flantor-StoryMode/map/maze_gen.gd")
static var _MazeGen = MazeGen  # calls go through this: lazy_preload makes const-preload calls slow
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
const TIMEOUT := 560

var maze
var ch: Rect2i
var lava
var rise
var ocean: Dictionary
var ceiling: int = 0
var top: int = 0


# --- shared with the other t369_* scenarios ---------------------------------------

func setup(h, gear: bool = true) -> bool:
	await h.until(func(): return not StageManager.isSwitchingStage(), 20.0)
	var ok: bool = await h.until(func(): return _RisingLava.find() != null and h.keeper() != null, 30.0)
	if not h.check("the run has the rising lava", ok):
		return false
	await h.wait(1.0)
	rise = _RisingLava.find()
	lava = Level.map.get_node("StoryLavaField")
	ocean = Level.map.tileData.get_meta("story_ocean")
	ceiling = int(ocean["ceiling"])
	top = int(ocean["top"])
	h.disable_waves()
	if gear and not Network.is_client():
		load("res://mods-unpacked/flantor-StoryMode/dev/boss_dev.gd").give_gear()
	return true


func cool(h) -> void:
	if lava != null:
		for k in h.local_keepers():
			lava.set_heat_of(k, 0.0)


# The way up: [rect top-left, bottom-right] in dig order, bottom first.
const ROUTE := [
	[Vector2i(3, 98), Vector2i(4, 151)],      # shaft A, through the ocean's ceiling
	[Vector2i(-12, 128), Vector2i(2, 129)],   # side tunnel S1 off A, to the left ...
	[Vector2i(-12, 130), Vector2i(-10, 131)], # ... with a dip at its end
	[Vector2i(3, 98), Vector2i(12, 99)],      # jog to shaft B
	[Vector2i(11, 48), Vector2i(12, 99)],     # shaft B
	[Vector2i(13, 70), Vector2i(26, 71)],     # side tunnel S2 off B, to the right
	[Vector2i(0, 48), Vector2i(12, 49)],      # jog to shaft C
	[Vector2i(0, 0), Vector2i(1, 49)],        # shaft C, up to the dome
]


func dig_route(h) -> void:
	for r in ROUTE:
		await dig_clean(h, r[0], r[1])
	clear_pocket_lava()
	await h.wait(0.5)


# The lava of pools and pockets the digging opened (it would pour into the
# shafts and blur what the flood line does): gone, the ocean's kept.
func clear_pocket_lava() -> void:
	for c: Vector2i in lava.mass.keys():
		if c.y < ceiling:
			lava.mass.erase(c)
	for c: Vector2i in lava.sources.keys():
		if c.y < ceiling:
			lava.sources.erase(c)
	lava.wake_all()


# dig_room without the magma pockets' lava (a pocket in the way would pour
# into the shafts) and with the gas held harmless.
func dig_clean(h, a: Vector2i, b: Vector2i) -> void:
	for y in range(a.y - 1, b.y + 2):
		for x in range(a.x - 1, b.x + 2):
			lava.magma.erase(Vector2i(x, y))
	var gas = Level.map.get_node_or_null("StoryGasField")
	if gas != null:
		gas.freeze_toxin = true
	await h.dig_room(a, b)
	clear_pocket_lava()



func place(h, k, cell: Vector2i) -> void:
	await h.teleport_tile(cell, k)
	await h.wait(0.3)




func boot() -> Dictionary:
	return {"seed": 12345, "free": true, "keeper": _Story.user_arg("keeper", "keeper1")}


func run(h) -> void:
	if not await setup(h):
		return
	await to_the_maze(h, true)
	if maze == null or not _Maze.is_up():
		return
	await after_reveal_checks(h)
	await overview(h, "maze_overview")
	if _Story.has_user_arg("overview"):
		return
	await climb(h)


# --- shared with the other t370_* scenarios -----------------------------------------

# The run up to the maze standing: the way up dug, the flood held up shaft A,
# into the lair by real input, Velle killed, the beat and the reveal (`live`:
# watched with shots and checks).
func to_the_maze(h, live: bool) -> void:
	var k = h.keeper()
	maze = _Maze.find()
	ch = Level.map.tileData.get_meta("story_boss_chamber")
	h.check("the maze node is there", maze != null)
	await dig_route(h)
	# The beat after Velle plays here (every other beat stays muted).
	var played: Array = Array(str(Data.ofOr("team1.story.beatsplayed", "")).split(",", false))
	played.erase(MazeData.BEAT_ID)
	Data.apply("team1.story.beatsplayed", ",".join(PackedStringArray(played)))
	# The rise, held 10 rows up shaft A once the lair is entered.
	var c0 := Vector2i(ch.position.x + int(LavaData.BOSS_CHAMBER_ENTRY[0]), ch.position.y - 1)
	await h.reveal(range(ceiling, ch.end.y + 1).map(func(y): return Vector2i(c0.x, y)))
	rise.dev_start()
	rise.dev_set_row(float(ceiling) - 10.0)
	await h.wait(0.3)
	await h.teleport_tile(c0 + Vector2i(0, -1), k)
	cool(h)
	h.down("ui_down")
	var t0: float = h.now()
	while h.now() - t0 < 20.0 and not _EndGame.is_lair_entered():
		await h.wait(0.05)
		cool(h)
	h.up("ui_down")
	if not _EndGame.is_lair_entered() and _Story.has_user_arg("lairhop"):
		# The Infiltrator doesn't drop through the seal on a held down key; the
		# chase pace check (#463) only needs it inside.
		h.note("lairhop: put inside the chamber")
		await h.teleport_tile(c0 + Vector2i(0, 3), k)
		await h.until(func(): return _EndGame.is_lair_entered(), 6.0)
	h.check("into the lair by real input; the rise stopped up shaft A", _EndGame.is_lair_entered() and _RisingLava.state() == "stopped" and lava.flood_active(), [_RisingLava.state(), lava.flood_stats()])
	var held_row: float = rise.row
	var fight: bool = await h.until(func(): return _Director.current() == "fight", 15.0)
	if not h.check("the fight starts", fight, _Director.current()):
		return
	await kill_velle(h)
	var chasing: bool = await h.until(func(): return _Director.current() == "chase", 12.0)
	if not h.check("when Velle falls the boss state is the chase", chasing, _Director.current()):
		return
	var boss = _Director.instance()
	if live:
		var beat: bool = await h.until(func(): return h.beat_box() != null, 8.0)
		h.check("the beat after Velle opens", beat and _Maze.state() == "beat" and maze.step == "beat", [_Maze.state(), maze.step])
		h.check("the chase waits for it (held, no tip has moved)", boss.chase.held and float(boss.chase.heads[0]) <= 0.0, [boss.chase.held, boss.chase.heads])
		h.check("the flood line is still held up shaft A under the beat", lava.flood_active() and is_equal_approx(rise.row, held_row), lava.flood_stats())
		if _Story.has_user_arg("savebeat"):
			SaveGame.saveGame("singleplayer", 71, true)
			h.note("saved slot 71 with the beat open")
		var id: String = await h.read_beat("velle_dead")
		h.check("it was the velle_dead beat", id == MazeData.BEAT_ID, id)
		var revealing: bool = await h.until(func(): return maze.step == "reveal", 4.0)
		h.check("when it closes the reveal starts (play frozen)", revealing and GameWorld.paused, [maze.step, GameWorld.paused])
		await h.frames(20)
		await h.shot("reveal_pull")
		await h.until(func(): return maze.rt >= 1.0, 3.0)
		h.check("the held flood line drains down shaft A", not lava.flood_active() or lava.fl_row > held_row + 3.0, lava.flood_stats())
		await h.shot("reveal_drain")
		await h.until(func(): return maze.rt >= 2.3, 3.0)
		await h.shot("reveal_burst")
		h.check("the maze bursts out bottom first: some rigs out, some not yet", maze.rigs.any(func(r): return r.extend > 0.5) and maze.rigs.any(func(r): return r.extend < 0.05), maze.rigs.map(func(r): return snappedf(r.extend, 0.1)))
		await h.burst("reveal", 6, 18)
		await h.until(func(): return maze.rt >= MazeData.ROAR_AT_S + 0.2, 4.0)
		await h.shot("reveal_roar")
		h.check("the ocean is down to the pool", absf(lava.ocean_level() - float(maze.layout["pool_row"])) < 0.6, [lava.ocean_level(), maze.layout["pool_row"]])
		h.check("still held while the reveal plays", boss.chase.held)
	var up: bool = await h.until(func(): return _Maze.is_up(), 15.0)
	if not h.check("the maze stands (state up)", up and _Maze.state() == "up", [maze.step, _Maze.state()]):
		return
	await h.frames(2)
	h.check("play resumes", not GameWorld.paused)


func after_reveal_checks(h) -> void:
	var boss = _Director.instance()
	var lay: Dictionary = maze.layout
	h.note("layout", {"tentacles": lay["tentacles"].size(), "route": lay["route_len"], "dead ends": lay["dead_ends"], "try": lay["try"], "ribs": lay["ribs"], "pool row": lay["pool_row"]})
	h.check("the held flood line is gone (drained, saved as such)", not lava.flood_active() and _RisingLava.state() == "drained" and str(Data.ofOr(RisingLava.STATE_KEY, "")) == "drained", [lava.flood_stats(), _RisingLava.state()])
	var pool_row: int = int(lay["pool_row"])
	var over: Array = []
	for c: Vector2i in lava.mass:
		if c.y < pool_row and c.y >= ceiling and float(lava.mass[c]) > 0.2:
			over.append([c, snappedf(float(lava.mass[c]), 0.01)])
	h.check("no lava over the pool's surface in the ocean or shaft A (a splash's film aside)", over.is_empty(), over.slice(0, 8))
	var pool_cells: int = lava.mass.keys().filter(func(c): return c.y >= pool_row and c.y <= int(ocean["bottom"])).size()
	h.check("the pool is there (%d cells)" % pool_cells, pool_cells > 40, pool_cells)
	var bodies: int = maze.rigs.reduce(func(a, r): return a + r.count + 1, 0)
	h.check("the maze has %d tentacles (%d bodies), all out" % [maze.rigs.size(), bodies], maze.rigs.size() >= 6 and maze.rigs.all(func(r): return r.extend >= 1.0))
	var outside: Array = []
	for r in maze.rigs:
		for b in r.bodies():
			if b.global_position.y < Level.map.getTilePos(Vector2(0, ceiling)).y:
				outside.append([r.name, Level.map.getTileCoord(b.global_position), Level.map.getTileCoord(r.base), r.count, snappedf(r.seg_len, 0.1), r.extend])
				break
	h.check("only in the lava ocean: no maze body over its ceiling", outside.is_empty(), outside)
	var ot = load("res://mods-unpacked/flantor-StoryMode/map/ocean_tentacles.gd").find()
	h.check("the great tentacles are the maze's tallest stalks, calmed", ot != null and ot.maze and ot.rigs.all(func(r): return r.target_share <= MazeData.GIANT_SHARE + 0.01), ot.rigs.map(func(r): return [snappedf(r.extend, 0.01), r.target_share]) if ot != null else null)
	var ship = _Ship.find()
	h.check("the ship stays locked", ship != null and _Ship.phase() == "locked", _Ship.phase() if ship != null else "no ship")
	h.check("the chase was let go once the maze stood", not boss.chase.held)


# The whole maze in one picture: the camera held over the ocean, zoomed out.
func overview(h, label: String, zoom: float = 0.55) -> void:
	var k = h.keeper()
	var cam = Level.viewports.getPlayerCam(k.playerId)
	var f: Rect2i = maze.layout["region"]
	var c: Vector2 = Level.map.getTilePos(Vector2(float(f.position.x + f.end.x - 1) * 0.5, float(f.position.y + f.end.y) * 0.5))
	c.x = Level.map.getTilePos(Vector2(float(ch.position.x) + float(ch.size.x) * 0.5, 0)).x
	var z0: float = cam.zoom.x
	var holder := _CamHold.new()
	holder.cam = cam
	holder.at = c
	holder.zoom = zoom
	h.add_child(holder)
	GameWorld.pause(true)
	await h.frames(4)
	await h.shot(label)
	holder.queue_free()
	await h.frames(1)
	cam.zoom = Vector2.ONE * float(cam.zoomStagePx) if "zoomStagePx" in cam else Vector2.ONE * z0
	GameWorld.unpause()
	await h.frames(2)
	h.snap_camera(k)


class _CamHold extends Node:
	var cam
	var at: Vector2
	var zoom: float = 0.5

	func _ready() -> void:
		process_priority = 200

	func _process(_d: float) -> void:
		if is_instance_valid(cam):
			cam.global_position = at
			cam.zoom = Vector2(zoom, zoom)


# A waypoint about halfway up where the route turns along a corridor (the
# corner after a gap), with open corridor the other way: the wrong turn.
func _detour_point(bot) -> int:
	var pts: Array = bot.points
	for i in range(pts.size() / 3, pts.size() - 2):
		var a: Vector2 = pts[i] - pts[i - 1]
		var b: Vector2 = pts[i + 1] - pts[i]
		if a.y < -10.0 and absf(a.x) < 2.0 and absf(b.y) < 2.0 and absf(b.x) > 10.0:
			# Room the other way?
			var c: Vector2i = Vector2i(Level.map.getTileCoord(pts[i]))
			var dir: int = -1 if b.x > 0.0 else 1
			var free: int = 0
			for s in range(1, 8):
				if Level.map.is_tile_empty(c + Vector2i(dir * s, 0)):
					free += 1
			if free >= 6:
				return i
	return -1


func kill_velle(h) -> void:
	var boss = _Director.instance()
	var velle = boss.velle
	velle.attack_enabled = false
	velle.spawn_bombs = false
	await h.until(func(): return velle.state == "fight", 8.0)
	await h.wait(1.3)
	for round in 10:
		cool(h)
		if _Director.current() != "fight" or velle.state == "dying":
			break
		for s: Dictionary in velle.stalks.duplicate():
			if s["alive"]:
				_Director.explosion_at(velle.to_global(s["pos"]), "bomb")
		await h.until(func(): return velle.is_open() or velle.state == "dying", 6.0)
		for i in 3:
			if velle.state == "open":
				_Director.explosion_at(velle.to_global(velle.eye_pos()), "bomb")
				await h.wait(0.15)
		await h.until(func(): return velle.state in ["fight", "dying", "dead"], 6.0)
		await h.wait(1.2)


# The way out by real input: the bot follows the route the generator found
# (the pool over an entry -> the exit row), then shaft A, home.
func climb(h, detour: bool = true) -> void:
	var k = h.keeper()
	var boss = _Director.instance()
	var bot = Bot.new()
	bot.setup(h, k, maze, Vector2i(3, ceiling - 1))
	if _Story.has_user_arg("botdraw"):
		bot.draw_route()
	# A wrong turn into a corridor's dead-end arm halfway up (flyers): the
	# chase follows the keeper in, or cuts the detour out of its trail.
	if detour and k.techId in ["keeper1", "keeper2"] and not _Story.has_user_arg("nodetour"):
		bot.detour_at = _detour_point(bot)
	var hits0: int = boss.chase.hits
	var t0: float = h.now()
	var shots: Dictionary = {}
	# Once a second (#463): the keeper's real speed, the chase's reference for
	# it, the lead tip's speed and the gap.
	var pace: Array = []
	var pace_at: Array = [h.now(), k.global_position]
	var res: Dictionary = await bot.run_route(func(stage: String, frac: float):
		cool(h)
		if h.now() - float(pace_at[0]) >= 1.0:
			var dt: float = h.now() - float(pace_at[0])
			pace.append([snappedf(k.global_position.distance_to(pace_at[1]) / dt, 1.0), snappedf(boss.chase.keeper_speed, 1.0), snappedf(boss.chase.speed, 1.0), snappedf(boss.chase.gap, 1.0)])
			pace_at[0] = h.now()
			pace_at[1] = k.global_position
		if boss.health.hearts() <= 2:
			boss.health.refill()
		if not shots.has(stage) and stage in ["pool", "mid", "top", "detour"]:
			shots[stage] = true
			h.call_deferred("note", "climb at " + stage, {"gap": snappedf(boss.chase.gap, 1.0), "tip speed": snappedf(boss.chase.speed, 1.0)})
			if stage in ["mid", "top"]:
				h.call_deferred("shot", "climb_%s_%s" % [k.techId, stage])
		if stage == "detour" and not shots.has("detour_shot") and bot.detoured.size() > 0 and h.now() - t0 > 0.0:
			shots["detour_shot"] = h.now()
		if shots.has("detour_shot") and not shots.has("detour_taken") and h.now() - float(shots["detour_shot"]) > 1.0:
			shots["detour_taken"] = true
			h.call_deferred("shot", "dead_end_arm_%s" % k.techId)
		if _Story.has_user_arg("save") and stage == "mid" and not shots.has("saved"):
			shots["saved"] = true
			SaveGame.saveGame("singleplayer", 70, true)
		, 150.0)
	h.note("climb", res)
	h.note("pace [keeper px/s, reference, tip px/s, gap]", pace)
	if not pace.is_empty():
		var sums: Array = [0.0, 0.0, 0.0]
		for p: Array in pace:
			for i in 3:
				sums[i] += float(p[i])
		h.note("pace mean", {"keeper": snappedf(sums[0] / pace.size(), 1.0), "reference": snappedf(sums[1] / pace.size(), 1.0), "tip": snappedf(sums[2] / pace.size(), 1.0), "hits": boss.chase.hits - hits0})
	h.check("%s climbs out of the lair and up through the maze by real input" % k.techId, res["reached"], res)
	h.check("the chase hunts it through the maze (the tips set off and follow)", float(boss.chase.heads[0]) > 200.0, [boss.chase.heads, boss.chase.gap])
	h.note("chase on the climb", {"hits": boss.chase.hits - hits0, "detours cut": boss.chase.cuts, "seconds": snappedf(h.now() - t0, 0.1), "detour": bot.detoured})
	if bot.detour_at >= 0:
		h.check("a wrong turn costs: the chase caught up or cut the detour out of its trail", boss.chase.cuts > 0 or boss.chase.hits > hits0, [boss.chase.cuts, boss.chase.hits - hits0, bot.detoured])
	if not res["reached"]:
		h.snap_camera(k)
		await h.wait(0.3)
		await h.shot("climb_stuck")
		return
	await h.shot("out_of_the_ocean")
	# Up shaft A and home (the t369 route): flown straight, real input.
	var home: bool = await bot.fly_home(func():
		cool(h)
		if boss.health.hearts() <= 2:
			boss.health.refill(), 90.0)
	h.check("home in the dome", home, h.keeper_tile())
	var finale: bool = await h.until(func(): return _Director.current() == "finale", 10.0)
	h.check("the final dome battle starts afterwards", finale, _Director.current())
	await h.wait(2.0)
	await h.shot("finale_after_the_maze")
