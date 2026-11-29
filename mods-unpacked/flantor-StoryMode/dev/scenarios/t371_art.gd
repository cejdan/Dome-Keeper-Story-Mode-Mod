extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# #371: the tentacles' art, shot for review. Huge map, seed 12345:
#   - the left ocean tentacle chained to its anchors (wide, then close on a
#     shackle), a keeper by its tip, the right one;
#   - the coil round the ship;
#   - three chains broken: the freed shackles and their stubs;
#   - the maze stood up (maze.dev_up()): among the tentacles, and wide.
# `-Extra "--tentstyle=N"` renders the concept looks (0 flesh, 1 crust,
# 2 veined with eyes); shots go to t371_art as usual. `--zoom=Z` zooms the
# camera for the close-ups. Checks: the skins are there, one per rig, with the
# rig's joints.

const Anchors = preload("res://mods-unpacked/flantor-StoryMode/map/chain_anchors.gd")
static var _Anchors = Anchors  # calls go through this: lazy_preload makes const-preload calls slow
const Ocean = preload("res://mods-unpacked/flantor-StoryMode/map/ocean_tentacles.gd")
static var _Ocean = Ocean  # calls go through this: lazy_preload makes const-preload calls slow
const Ship = preload("res://mods-unpacked/flantor-StoryMode/endgame/ship.gd")
static var _Ship = Ship  # calls go through this: lazy_preload makes const-preload calls slow
const Maze = preload("res://mods-unpacked/flantor-StoryMode/endgame/maze.gd")
static var _Maze = Maze  # calls go through this: lazy_preload makes const-preload calls slow
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow

const TIMEOUT := 400

var lava
var anchors
var tents
var _hold = null


func boot() -> Dictionary:
	return {"seed": 12345}


func cool(h) -> void:
	if lava != null:
		for k in h.local_keepers():
			lava.set_heat_of(k, 0.0)


# The camera held on `at` at `zoom` (over the keeper's own).
func hold_cam(h, at: Vector2, zoom: float) -> void:
	if _hold == null:
		_hold = _Hold.new()
		_hold.cam = Level.viewports.getPlayerCam(h.keeper().playerId)
		h.add_child(_hold)
	_hold.at = at
	_hold.zoom = zoom


func free_cam() -> void:
	if _hold != null:
		_hold.queue_free()
		_hold = null


func look(h, keeper_at: Vector2, cam_at: Vector2, zoom: float, label: String, settle: float = 1.0) -> void:
	h.keeper().teleport(keeper_at)
	tents.refresh_near()
	hold_cam(h, cam_at, zoom)
	await h.wait(settle)
	cool(h)
	await h.shot(label)


func run(h) -> void:
	await h.until(func(): return not StageManager.isSwitchingStage(), 20.0)
	var ok: bool = await h.until(func(): return _Anchors.find() != null and _Ocean.find() != null and h.keeper() != null, 30.0)
	if not h.check("the run has chain anchors and tentacles", ok):
		return
	await h.wait(1.0)
	anchors = _Anchors.find()
	tents = _Ocean.find()
	lava = Level.map.get_node_or_null("StoryLavaField")
	h.disable_waves()
	load("res://mods-unpacked/flantor-StoryMode/dev/boss_dev.gd").give_gear()
	var z0: float = Level.viewports.getPlayerCam(h.keeper().playerId).zoom.x
	var zoom: float = float(_Story.user_arg("zoom", "1.0")) * z0
	h.note("camera zoom", z0)
	var style: int = int(_Story.user_arg("tentstyle", "0"))
	h.note("style", style)
	for r in tents.rigs:
		h.check("%s wears a skin with a joint per segment joint and its tip" % r.name, r.skin != null and r.skin.joints >= r.count + 1, [r.skin.joints if r.skin != null else -1, r.count])
	# The ocean in sight.
	var td = Level.map.tileData
	var om: Dictionary = td.get_meta("story_ocean")
	var room: Rect2i = td.get_meta("story_boss_chamber")
	var cells: Array = []
	for y in range(int(om["ceiling"]), room.end.y + 1):
		for x in range(int(om["x0"]) - 2, int(om["x1"]) + 3):
			cells.append(Vector2i(x, y))
	await h.reveal(cells)
	await h.wait(1.0)
	var r0 = tents.rigs[0]
	var mine: Array = anchors.anchors.filter(func(a): return a["tentacle"] == 0)
	mine.sort_custom(func(a, b): return a["centre"].y < b["centre"].y)
	# Chained: the left tentacle between its anchors.
	var a_mid: Dictionary = mine[mine.size() / 2]
	var at: Vector2 = anchors._attach(a_mid)
	await look(h, r0.pad_top_now() + Vector2(40, -20), (a_mid["centre"] + at) * 0.5, 1.0 * zoom, "chained_wide")
	await look(h, r0.pad_top_now() + Vector2(40, -20), at, 2.0 * zoom, "shackle_close")
	# A keeper by the tip.
	var tip: Vector2 = r0.pad_top_now()
	var side: float = 1.0 if r0.base.x < 0.0 else -1.0
	await look(h, tip + Vector2(side * 30.0, -14.0), tip + Vector2(0, 40), 1.6 * zoom, "keeper_by_tip")
	# The right one.
	if tents.rigs.size() > 1:
		var r1 = tents.rigs[1]
		await look(h, r1.pad_top_now() + Vector2(-40, -14), r1.pad_top_now() + Vector2(0, 160), 0.8 * zoom, "right_tentacle")
	# The coil round the ship.
	var ship = _Ship.find()
	if ship != null:
		var home: Vector2 = ship.to_global(ship.ocean_home)
		await look(h, home + Vector2(-150, -70), home + Vector2(0, 30), 1.0 * zoom, "coil", 2.0)
		await look(h, home + Vector2(-150, -70), home + Vector2(-30, 20), 2.0 * zoom, "coil_close", 0.5)
	# Three chains broken (quietly): freed shackles, stubs.
	var broke: int = 0
	for a in mine:
		if broke >= 3:
			break
		anchors.dev_break(a["id"], true)
		broke += 1
		await h.wait(0.3)
	await h.wait(2.0)
	at = anchors._attach(mine[0])
	await look(h, r0.pad_top_now() + Vector2(40, -20), at, 2.0 * zoom, "freed_close")
	await look(h, r0.pad_top_now() + Vector2(40, -20), (mine[1]["centre"] + at) * 0.5, 1.0 * zoom, "freed_wide")
	# The maze.
	if _Story.has_user_arg("nomaze"):
		free_cam()
		return
	var maze = _Maze.find()
	if maze == null:
		h.note("no maze node")
		free_cam()
		return
	maze.dev_up()
	await h.until(func(): return _Maze.is_up(), 10.0)
	await h.wait(1.0)
	var route: Array = maze.layout["route"]
	var mid: Vector2i = route[route.size() / 2]
	var f: Rect2i = maze.layout["region"]
	var mc: Array = []
	for y in range(f.position.y, f.end.y):
		for x in range(f.position.x, f.end.x):
			mc.append(Vector2i(x, y))
	await h.reveal(mc)
	var p: Vector2 = Level.map.getTilePos(Vector2(mid))
	h.keeper().teleport(p)
	maze._refresh_near()
	hold_cam(h, p, 1.0 * zoom)
	await h.wait(1.5)
	await h.shot("maze_in")
	hold_cam(h, Level.map.getTilePos(Vector2(float(f.position.x + f.end.x) * 0.5, float(f.position.y + f.end.y) * 0.5)), 0.2 * zoom)
	maze._refresh_near()
	await h.wait(1.0)
	await h.shot("maze_wide")
	for r in maze.rigs:
		if r.skin == null:
			h.check("every maze rig wears a skin", false, r.name)
			break
	free_cam()


class _Hold extends Node:
	var cam
	var at: Vector2
	var zoom: float = 1.0

	func _ready() -> void:
		process_priority = 200

	func _process(_d: float) -> void:
		if is_instance_valid(cam):
			cam.global_position = at
			cam.zoom = Vector2(zoom, zoom)
