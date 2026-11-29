extends "res://mods-unpacked/flantor-StoryMode/dev/mp_scenario.gd"

# #370: client half. Its keeper waits up shaft A in the mine (not in the
# ocean) while the host fights. When Velle falls the beat opens here too (the
# team's beat); then the host's "rise": this instance plays the reveal itself
# (play frozen, its camera over the ocean, the flood drained, the ocean sunk,
# the maze bursting out) and the maze stands here with the host's layout (the
# same tentacles and route, worked out here from the map facts), its clock
# following the host's within a hair, the flood drained (state "drained"),
# the ocean down to the pool from the lava stream, the ship locked, the
# chase a puppet that sets off. Its keeper then flies down into the maze and
# the camera is its own again. Pair: t370_mp_host.

const RisingLava = preload("res://mods-unpacked/flantor-StoryMode/endgame/rising_lava.gd")
static var _RisingLava = RisingLava  # calls go through this: lazy_preload makes const-preload calls slow
const Maze = preload("res://mods-unpacked/flantor-StoryMode/endgame/maze.gd")
static var _Maze = Maze  # calls go through this: lazy_preload makes const-preload calls slow
const Ship = preload("res://mods-unpacked/flantor-StoryMode/endgame/ship.gd")
static var _Ship = Ship  # calls go through this: lazy_preload makes const-preload calls slow
const Director = preload("res://mods-unpacked/flantor-StoryMode/boss/boss_director.gd")
static var _Director = Director  # calls go through this: lazy_preload makes const-preload calls slow
const TIMEOUT := 520


func boot() -> Dictionary:
	return {"netjoin": true}


func run(h) -> void:
	h.check("this is a client", not h.multiplayer.is_server())
	var dug = await shared(h, "dug", 200.0)
	if not h.check("host dug the shaft", dug != null):
		return
	await h.until(func(): return _Maze.find() != null, 30.0)
	var maze = _Maze.find()
	var lava = Level.map.get_node("StoryLavaField")
	var ocean: Dictionary = Level.map.tileData.get_meta("story_ocean")
	var ceiling: int = int(ocean["ceiling"])
	h.check("client: the maze node is built, idle", maze != null and maze.step == "idle")
	var gas = Level.map.get_node_or_null("StoryGasField")
	if gas != null:
		gas.freeze_toxin = true
	var k = h.keeper()
	await h.teleport_tile(Vector2i(3, ceiling - 20))
	await shared(h, "fight", 120.0)
	var beat = await shared(h, "beat", 120.0)
	var open: bool = await h.until(func(): return h.beat_box() != null, 10.0)
	h.check("client: the beat after Velle opens here too", open)
	await h.read_beat("client_velle_dead")
	var reveal: bool = await h.until(func(): return maze.step == "reveal", 30.0)
	h.check("client: the host's word starts the reveal here (play frozen)", reveal and GameWorld.paused, [maze.step, GameWorld.paused])
	await h.wait(2.6)
	await h.shot("client_reveal")
	var up: bool = await h.until(func(): return maze.step == "up", 20.0)
	h.check("client: the maze stands here", up)
	var host_maze = await shared(h, "maze", 30.0)
	if host_maze == null or not up:
		h.check("client: the host's maze facts came", false)
		return
	h.check("client: the same maze as the host's (worked out here from the map facts)", maze.rigs.size() == int(host_maze["rigs"]) and int(maze.layout["route_len"]) == int(host_maze["route"]) and int(maze.layout["try"]) == int(host_maze["try"]), [maze.rigs.size(), maze.layout["route_len"], host_maze])
	await h.wait(1.0)
	h.check("client: play resumed", not GameWorld.paused)
	h.check("client: the flood drained here", not lava.flood_active() and _RisingLava.state() == "drained", [lava.flood_stats(), _RisingLava.state()])
	var pool_row: int = int(host_maze["pool"])
	var over: Array = lava.mass.keys().filter(func(c): return c.y < pool_row and c.y > ceiling)
	h.check("client: no lava over the pool in the ocean", over.is_empty(), over.slice(0, 6))
	h.check("client: the ship stays locked", _Ship.find() != null and _Ship.phase() == "locked", _Ship.phase())
	h.check("client: the keeper waited in the mine: still there, its camera its own", Level.map.getTileCoord(k.global_position).y < ceiling, Level.map.getTileCoord(k.global_position))
	var diffs: Array = []
	var last_seen: int = -1
	var t_end: float = h.now() + 9.0
	while h.now() < t_end:
		await h.wait(0.2)
		lava.set_heat_of(k, 0.0)
		var c = await shared(h, "clock", 5.0)
		if c != null and int(c[1]) != last_seen:
			last_seen = int(c[1])
			diffs.append(snappedf(float(c[0]) - maze.clock, 0.001))
	h.note("client: host clock - client clock, as each word arrived", diffs)
	h.check("client: its wave clock follows the host's (within 0.3, the word itself comes late)", not diffs.is_empty() and diffs.all(func(d): return absf(d) < 0.3), diffs)
	var boss = _Director.instance()
	h.check("client: the chase here is a puppet that set off", boss.chase != null and boss.chase.puppet and float(boss.chase.heads[0]) > 0.0, boss.chase.heads if boss.chase != null else null)
	# Down into the maze: the client's own keeper among its tentacles.
	h.down("ui_down")
	await h.wait(0.3)
	h.up("ui_down")
	await h.teleport_tile(Vector2i(3, ceiling + 2))
	await h.wait(1.5)
	await h.shot("client_in_the_maze")
	await shared(h, "done", 30.0)
