extends "res://mods-unpacked/flantor-StoryMode/dev/mp_scenario.gd"

# #370: a late join into the tentacle maze. The client of t370_mp_client left
# mid-chase; this instance joins the run again as its keeper (`mp_playtest.ps1
# t370_mp_host t370_mp_client -Extra "--rejoin" -Rejoin t370_mp_rejoin`). With
# no reveal to watch, it builds the maze at once from the map facts and the
# seed (the host's tentacles and route), the flood drained, the ocean a pool
# (the lava's full sync), play running, its wave clock on the host's, the
# boss state the chase with a puppet chase.

const RisingLava = preload("res://mods-unpacked/flantor-StoryMode/endgame/rising_lava.gd")
static var _RisingLava = RisingLava  # calls go through this: lazy_preload makes const-preload calls slow
const Maze = preload("res://mods-unpacked/flantor-StoryMode/endgame/maze.gd")
static var _Maze = Maze  # calls go through this: lazy_preload makes const-preload calls slow
const Director = preload("res://mods-unpacked/flantor-StoryMode/boss/boss_director.gd")
static var _Director = Director  # calls go through this: lazy_preload makes const-preload calls slow
const TIMEOUT := 300


func boot() -> Dictionary:
	return {"netjoin": true}


func run(h) -> void:
	h.check("this is a client", not h.multiplayer.is_server())
	var host_maze = await shared(h, "maze2", 90.0)
	if not h.check("the host's maze facts came", host_maze != null):
		return
	var maze = _Maze.find()
	var up: bool = await h.until(func(): return maze != null and maze.step == "up", 20.0)
	h.check("late join: the maze stands here at once (no reveal)", up and not maze.events.any(func(e): return e.get("what") == "reveal"), maze.events if maze != null else null)
	if not up:
		return
	h.check("late join: the host's maze", maze.rigs.size() == int(host_maze["rigs"]) and int(maze.layout["route_len"]) == int(host_maze["route"]), [maze.rigs.size(), maze.layout["route_len"], host_maze])
	var lava = Level.map.get_node("StoryLavaField")
	var ocean: Dictionary = Level.map.tileData.get_meta("story_ocean")
	var ceiling: int = int(ocean["ceiling"])
	await h.wait(2.0)
	h.check("late join: no flood line, state drained", not lava.flood_active() and _RisingLava.state() == "drained", [lava.flood_stats(), _RisingLava.state()])
	var over: Array = lava.mass.keys().filter(func(c): return c.y < int(host_maze["pool"]) and c.y > ceiling)
	var pool: Array = lava.mass.keys().filter(func(c): return c.y >= int(host_maze["pool"]) and c.y <= int(ocean["bottom"]))
	h.check("late join: the ocean is the pool (from the lava's sync)", over.is_empty() and pool.size() > 40, [over.size(), pool.size()])
	h.check("late join: play runs", not GameWorld.paused)
	h.check("late join: in the chase, a puppet chase", _Director.current() == "chase" and _Director.instance().chase != null and _Director.instance().chase.puppet, _Director.current())
	# Compare once the host's clock has reached this instance (a late joiner
	# counts from 0 until its first maze_clock message, then snaps onto it).
	var told: bool = await h.until(func(): return maze._net_clock >= 0.0, 5.0)
	h.check("late join: the host's wave clock reaches it", told)
	await h.wait(0.4)
	var diffs: Array = []
	var last_seen: int = -1
	var t_end: float = h.now() + 8.0
	while h.now() < t_end:
		await h.wait(0.2)
		var c = await shared(h, "clock", 5.0)
		if c != null and int(c[1]) != last_seen:
			last_seen = int(c[1])
			diffs.append(snappedf(float(c[0]) - maze.clock, 0.001))
	h.check("late join: its wave clock follows the host's", diffs.size() >= 3 and diffs.slice(1).all(func(d): return absf(d) < 0.3), diffs)
	var route: Array = maze.layout["route"]
	await h.teleport_tile(route[route.size() / 2])
	await h.wait(1.5)
	await h.shot("rejoin_in_the_maze")
