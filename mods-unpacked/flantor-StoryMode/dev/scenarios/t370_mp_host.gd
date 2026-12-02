extends "res://mods-unpacked/flantor-StoryMode/dev/mp_scenario.gd"

# #370: host half of the online check for the tentacle maze. Both Engineers.
# The host frees the chains, digs shaft A up from the ocean (its tiles break on
# the client too), holds a flood up it, and its keeper goes into the lair (the
# rise stops); the client's keeper stays up shaft A in the mine, out of the
# ocean. The host kills Velle: the beat opens for the team, then every peer
# plays the reveal, led by the host ("rise", "up"). The host shares its
# maze's facts (tentacle count, layout route) and its wave clock every second
# for the client to compare, its keeper climbs into the maze. Then both quit.
# Pair: t370_mp_client.

const EndGame = preload("res://mods-unpacked/flantor-StoryMode/endgame/end_game.gd")
static var _EndGame = EndGame  # calls go through this: lazy_preload makes const-preload calls slow
const RisingLava = preload("res://mods-unpacked/flantor-StoryMode/endgame/rising_lava.gd")
static var _RisingLava = RisingLava  # calls go through this: lazy_preload makes const-preload calls slow
const Maze = preload("res://mods-unpacked/flantor-StoryMode/endgame/maze.gd")
static var _Maze = Maze  # calls go through this: lazy_preload makes const-preload calls slow
const Director = preload("res://mods-unpacked/flantor-StoryMode/boss/boss_director.gd")
static var _Director = Director  # calls go through this: lazy_preload makes const-preload calls slow
const Base = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t370_maze.gd")
const MazeData = preload("res://mods-unpacked/flantor-StoryMode/data/maze.gd")
const TIMEOUT := 520


func boot() -> Dictionary:
	return {"loadout": true, "nethost": true}


func run(h) -> void:
	if not await host_start(h):
		return
	var ok: bool = await h.until(func(): return _Maze.find() != null and _RisingLava.find() != null, 20.0)
	if not h.check("host: the maze node is built", ok):
		return
	var base = Base.new()
	base.rise = _RisingLava.find()
	base.lava = Level.map.get_node("StoryLavaField")
	base.ocean = Level.map.tileData.get_meta("story_ocean")
	base.ceiling = int(base.ocean["ceiling"])
	base.top = int(base.ocean["top"])
	base.maze = _Maze.find()
	base.ch = Level.map.tileData.get_meta("story_boss_chamber")
	h.disable_waves()
	load("res://mods-unpacked/flantor-StoryMode/dev/boss_dev.gd").give_gear()
	load("res://mods-unpacked/flantor-StoryMode/map/chain_anchors.gd").find().dev_free_all()
	_EndGame.dev_free()
	await base.dig_clean(h, Vector2i(3, 120), Vector2i(4, base.ceiling))
	var played: Array = Array(str(Data.ofOr("team1.story.beatsplayed", "")).split(",", false))
	played.erase(MazeData.BEAT_ID)
	Data.apply("team1.story.beatsplayed", ",".join(PackedStringArray(played)))
	share("dug", true)
	await h.wait(4.0)
	base.rise.dev_start()
	base.rise.dev_set_row(float(base.ceiling) - 6.0)
	var k = h.keeper()
	var c0 := Vector2i(base.ch.position.x + 3, base.ch.position.y + 2)
	await h.teleport_tile(c0, k)
	var fight: bool = await h.until(func(): return _Director.current() == "fight", 20.0)
	h.check("host: into the lair, the fight starts, the rise stopped", fight and _RisingLava.state() == "stopped", [_Director.current(), _RisingLava.state()])
	if not fight:
		return
	share("fight", true)
	await base.kill_velle(h)
	await h.until(func(): return h.beat_box() != null, 10.0)
	await h.wait(1.0)
	await h.shot("host_beat")
	share("beat", true)
	await h.wait(3.0)
	await h.read_beat("velle_dead")
	var up: bool = await h.until(func(): return _Maze.is_up(), 20.0)
	h.check("host: the maze stands after the reveal", up)
	if not up:
		return
	var lay: Dictionary = base.maze.layout
	share("maze", {"rigs": base.maze.rigs.size(), "route": lay["route_len"], "try": lay["try"], "pool": lay["pool_row"]})
	await h.shot("host_maze")
	var boss = _Director.instance()
	# The host's keeper waits in the maze: the chase is the client's test here.
	boss.health.invulnerable = 9999.0
	h.get_tree().process_frame.connect(func():
		if boss.health != null and is_instance_valid(boss.health) and boss.health.hearts() < 3:
			boss.health.refill())
	var t_end: float = h.now() + 12.0
	while h.now() < t_end:
		await h.wait(1.0)
		base.cool(h)
		boss.health.refill()
		share("clock", [snappedf(base.maze.clock, 0.0001), Time.get_ticks_msec()])
	h.check("host: the chase set off", float(boss.chase.heads[0]) > 0.0 and not boss.chase.held, boss.chase.heads)
	share("done", true)
	if not _Story_rejoin():
		await h.wait(3.0)
		await host_wait_clients_left(h)
		return
	# The late join (`mp_playtest.ps1 ... -Rejoin t370_mp_rejoin`): the client
	# leaves mid-chase and joins the run again as its keeper.
	var left: bool = await h.until(func(): return Network.clients.is_empty(), 60.0)
	h.check("host: the client left mid-chase", left)
	var back: bool = await h.until(func(): return not Network.clients.is_empty() and Network.clients.all(func(c): return c.connection_state == Network.ConnectionState.LEVEL_STAGE_SYNC), 150.0)
	h.check("host: it joined the run again", back)
	if not back:
		return
	share("maze2", {"rigs": base.maze.rigs.size(), "route": lay["route_len"], "try": lay["try"], "pool": lay["pool_row"]})
	var t2: float = h.now() + 20.0
	while h.now() < t2 and not Network.clients.is_empty():
		await h.wait(1.0)
		base.cool(h)
		boss.health.refill()
		share("clock", [snappedf(base.maze.clock, 0.0001), Time.get_ticks_msec()])
	await host_wait_clients_left(h, 60.0)


func _Story_rejoin() -> bool:
	return load("res://mods-unpacked/flantor-StoryMode/story.gd").has_user_arg("rejoin")
