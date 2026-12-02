extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# #370: the tentacle maze in splitscreen (#231). Two Engineers; the chains
# broken quietly, the t369 way up dug. Keeper 1 goes into the lair (the fight),
# keeper 2 waits far up shaft B in the mine. Velle is killed: the beat (muted
# here), then the reveal: both cameras pull up over the ocean (both halves show
# the maze growing), both come back to their own keepers after it, play
# resumes for both. Keeper 2 was never in the ocean: it stays put, untouched.
# Then keeper 2 comes down into the maze and keeper 1 climbs from the pool:
# both halves show the maze, each its own part.

const Split = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t231_split_restart.gd")
static var _Split = Split  # calls go through this: lazy_preload makes const-preload calls slow
const Base = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t370_maze.gd")
const Maze = preload("res://mods-unpacked/flantor-StoryMode/endgame/maze.gd")
static var _Maze = Maze  # calls go through this: lazy_preload makes const-preload calls slow
const Director = preload("res://mods-unpacked/flantor-StoryMode/boss/boss_director.gd")
static var _Director = Director  # calls go through this: lazy_preload makes const-preload calls slow
const TIMEOUT := 420


func boot() -> Dictionary:
	return {"loadout": true, "splitscreen": true}


func run(h) -> void:
	if not await _Split.start_split(h):
		return
	var base = Base.new()
	if not await base.setup(h):
		return
	var k1 = Keepers.getLocalKeeperByDeviceId(0)
	var k2 = Keepers.getLocalKeeperByDeviceId(1)
	load("res://mods-unpacked/flantor-StoryMode/map/chain_anchors.gd").find().dev_free_all()
	load("res://mods-unpacked/flantor-StoryMode/endgame/end_game.gd").dev_free()
	base.maze = _Maze.find()
	base.ch = Level.map.tileData.get_meta("story_boss_chamber")
	await base.dig_route(h)
	await h.teleport_tile(Vector2i(11, 70), k2)
	h.snap_camera(k2)
	var c0 := Vector2i(base.ch.position.x + 3, base.ch.position.y + 2)
	await h.teleport_tile(c0, k1)
	h.snap_camera(k1)
	var fight: bool = await h.until(func(): return _Director.current() == "fight", 20.0)
	if not h.check("keeper 1 in the lair: the fight", fight, _Director.current()):
		return
	await base.kill_velle(h)
	var k2_at: Vector2 = k2.global_position
	var rev: bool = await h.until(func(): return base.maze.step == "reveal", 20.0)
	h.check("the reveal plays", rev)
	h.check("both cameras are in it", base.maze._cams.size() == 2, base.maze._cams.keys())
	await h.wait(3.0)
	await h.shot("split_reveal_both_halves")
	var up: bool = await h.until(func(): return _Maze.is_up(), 15.0)
	h.check("the maze stands", up)
	await h.wait(1.0)
	var cam1 = Level.viewports.getPlayerCam(k1.playerId)
	var cam2 = Level.viewports.getPlayerCam(k2.playerId)
	h.check("each camera back on its own keeper", cam1.global_position.distance_to(k1.global_position) < 200.0 and cam2.global_position.distance_to(k2.global_position) < 200.0,
		[cam1.global_position.distance_to(k1.global_position), cam2.global_position.distance_to(k2.global_position)])
	h.check("keeper 2 (never in the ocean) is where it was", k2.global_position.distance_to(k2_at) < 30.0, [k2_at, k2.global_position])
	h.check("play resumed for both", not GameWorld.paused)
	await h.shot("split_after")
	# Keeper 2 comes down into the maze's top, keeper 1 up out of the pool.
	var route: Array = base.maze.layout["route"]
	await h.teleport_tile(route[route.size() - 3], k2)
	await h.teleport_tile(route[route.size() / 3], k1)
	h.snap_camera(k1)
	h.snap_camera(k2)
	var boss = _Director.instance()
	boss.health.invulnerable = 9999.0
	await h.wait(1.5)
	h.check("both keepers' tentacles pose (each near its own)", base.maze.active_count() >= 2, base.maze.active_count())
	await h.shot("split_both_in_the_maze")
