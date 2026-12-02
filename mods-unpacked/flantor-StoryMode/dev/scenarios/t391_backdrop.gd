extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t347_meter.gd"

# #391: the deep-cave backdrop behind the lava ocean, with the ship held far
# back in it (huge map, seed 12345; `--mapsize=` for the other sizes, `--nocut`
# stops before the last chain). Shots for review in ..\playtest_out\t391_backdrop:
#   chained_wide      the ocean's air band, wide: the backdrop between the two
#                     chained tentacles, the far ship in its coil
#   far_ship_close    the far ship close up
#   still_diff        #400: two frames 4 s apart over it, changed pixels red
#   keeper_foreground a keeper on a tentacle's tip in front of it
#   parallax_*        the same spot with the view moved left and right
#   forward_*         the cutscene: the far coil brings the ship forward out
#                     of the backdrop and drags it under the near lava
#   rising_*          the rising lava filling the air band over it
#   maze_*            the drained ocean with the maze up
# Checks: the backdrop is built and fades in once the band is seen; the far
# ship is behind the lava, between the backdrop's layers, small, inside the
# band; nothing of it collides; it and the backdrop hold still (#400: the
# ship's position, and a pixel diff over them 4 s apart); the cutscene still sets the ship down at the
# dome (taken, handed over at full size, landed live); the backdrop dims with
# the maze up. Frame meter: the ocean with the backdrop and the far ship on
# screen vs the same spot with both hidden, three times each.

const Ship = preload("res://mods-unpacked/flantor-StoryMode/endgame/ship.gd")
static var _Ship = Ship  # calls go through this: lazy_preload makes const-preload calls slow
const ShipData = preload("res://mods-unpacked/flantor-StoryMode/data/ship.gd")
const Backdrop = preload("res://mods-unpacked/flantor-StoryMode/endgame/cave_backdrop.gd")
static var _Backdrop = Backdrop  # calls go through this: lazy_preload makes const-preload calls slow
const BD = preload("res://mods-unpacked/flantor-StoryMode/data/cave_backdrop.gd")
const Anchors = preload("res://mods-unpacked/flantor-StoryMode/map/chain_anchors.gd")
static var _Anchors = Anchors  # calls go through this: lazy_preload makes const-preload calls slow
const Ocean = preload("res://mods-unpacked/flantor-StoryMode/map/ocean_tentacles.gd")
static var _Ocean = Ocean  # calls go through this: lazy_preload makes const-preload calls slow
const LastChain = preload("res://mods-unpacked/flantor-StoryMode/endgame/last_chain.gd")
static var _LastChain = LastChain  # calls go through this: lazy_preload makes const-preload calls slow
const Maze = preload("res://mods-unpacked/flantor-StoryMode/endgame/maze.gd")
static var _Maze = Maze  # calls go through this: lazy_preload makes const-preload calls slow
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const TIMEOUT := 400
const MAX_ADDED_MS := 0.3

var _hold = null
var ship
var bd
var tents
var anchors


func boot() -> Dictionary:
	return {"seed": 12345}


func cool(h) -> void:
	if _lava != null:
		for k in h.local_keepers():
			_lava.set_heat_of(k, 0.0)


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


func run(h) -> void:
	await h.until(func(): return not StageManager.isSwitchingStage(), 20.0)
	var ok: bool = await h.until(func(): return _Ship.find() != null and _Ocean.find() != null and _Anchors.find() != null and h.keeper() != null, 30.0)
	if not h.check("the run has a ship, tentacles and anchors", ok):
		return
	await h.wait(1.0)
	ship = _Ship.find()
	bd = _Backdrop.find()
	tents = _Ocean.find()
	anchors = _Anchors.find()
	h.disable_waves()
	load("res://mods-unpacked/flantor-StoryMode/dev/boss_dev.gd").give_gear()
	if not h.check("the backdrop is built", bd != null):
		return
	var k = h.keeper()
	var z0: float = Level.viewports.getPlayerCam(k.playerId).zoom.x
	h.note("camera zoom", z0)
	h.check("before the ocean is seen, the backdrop is not drawn", not bd.seen and not bd.get_node("Back").visible, [bd.seen])
	meter_start(h)
	await h.wait(0.5)
	await measure(h, "surface (backdrop far)", 3.0)
	# The ocean in sight.
	var td = Level.map.tileData
	var om: Dictionary = td.get_meta("story_ocean")
	var room: Rect2i = td.get_meta("story_boss_chamber")
	var cells: Array = []
	for y in range(int(om["ceiling"]), room.end.y + 1):
		for x in range(int(om["x0"]) - 2, int(om["x1"]) + 3):
			cells.append(Vector2i(x, y))
	await h.reveal(cells)
	var a: Vector2 = tents.rigs[0].pad_top_now()
	var b: Vector2 = tents.rigs[1].pad_top_now()
	var band_mid: float = (bd.band_top + bd.lava_y) * 0.5
	var far: Vector2 = ship.to_global(ship.far_home)
	k.teleport(a + Vector2(0, -16))
	tents.refresh_near()
	hold_cam(h, Vector2(far.x, band_mid + 30.0), z0 * 0.8)
	await h.wait(2.0)
	cool(h)
	h.check("seen: it has faded in", bd.seen and bd._alpha >= 1.0 and bd.get_node("Back").visible, [bd.seen, bd._alpha])
	h.check("the far ship is drawn, behind the lava, between the backdrop's layers", ship.ocean.visible and not ship.ocean.z_as_relative and ship.ocean.z_index == BD.Z_SHIP
		and BD.Z_BACK < BD.Z_SHIP and BD.Z_SHIP < BD.Z_FRONT and BD.Z_FRONT < 0,
		[ship.ocean.visible, ship.ocean.z_index, ship.ocean.z_as_relative])
	var bodies: Array = ship.find_children("*", "CollisionObject2D", true, false) + bd.find_children("*", "CollisionObject2D", true, false)
	var on: Array = bodies.filter(func(x): return x is PhysicsBody2D or (x is Area2D and x.monitorable))
	h.check("nothing of it collides", on.is_empty(), on.map(func(x): return str(x.get_path())))
	var g: Transform2D = ship._ocean_ship.get_global_transform()
	var fin: Vector2 = g * Vector2(-117, -56)
	var tail: Vector2 = g * Vector2(-147, 0)
	var nose: Vector2 = g * Vector2(124, 0)
	var belly: Vector2 = g * Vector2(0, 30)
	h.check("small, inside the air band, over the far sea's horizon", is_equal_approx(ship._k, ShipData.FAR_SCALE) and fin.y > bd.band_top + 2.0 and belly.y < bd.horizon_y and nose.x - tail.x < 100.0,
		{"k": ship._k, "band_top": bd.band_top, "fin": fin, "belly": belly, "horizon": bd.horizon_y, "length": nose.x - tail.x})
	await h.shot("chained_wide")
	# Close on the far ship: it and the backdrop hold still (#400).
	hold_cam(h, far + Vector2(0, 8), z0 * 2.4)
	await h.wait(1.0)
	await h.shot("far_ship_close")
	var xs: Array = []
	var ys: Array = []
	for i in 24:
		await h.wait(0.25)
		xs.append(ship.ocean.position.x)
		ys.append(ship.ocean.position.y)
	h.note("far ship over 6 s (px)", {"x": [xs.min(), xs.max()], "y": [ys.min(), ys.max()]})
	h.check("#400: the far ship holds still", xs.max() == xs.min() and ys.max() == ys.min(), [xs.max() - xs.min(), ys.max() - ys.min()])
	await still_check(h, far)
	await h.burst("far_still", 6, 20)
	# A keeper on the left tentacle's tip, in front of it all.
	var tip: Vector2 = tents.rigs[0].pad_top_now()
	k.teleport(tip + Vector2(0, -14))
	tents.refresh_near()
	hold_cam(h, Vector2((tip.x + far.x) * 0.5, band_mid + 10.0), z0 * 1.3)
	await h.wait(0.6)
	cool(h)
	await h.shot("keeper_foreground")
	# Parallax: the view moved left and right (the far layers slide less).
	for dx in [-240.0, 240.0]:
		hold_cam(h, Vector2(far.x + dx, band_mid + 20.0), z0 * 1.0)
		await h.wait(0.5)
		await h.shot("parallax_%s" % ("left" if dx < 0 else "right"))
	# The frame cost: the wide view, on vs hidden, twice each.
	hold_cam(h, Vector2(far.x, band_mid + 30.0), z0 * 0.8)
	k.teleport(a + Vector2(0, -16))
	await h.wait(1.0)
	for i in 3:
		bd.visible = false
		ship.ocean.visible = false
		ship.process_mode = Node.PROCESS_MODE_DISABLED
		bd.process_mode = Node.PROCESS_MODE_DISABLED
		await h.wait(0.8)
		cool(h)
		await measure(h, "ocean, backdrop hidden %d" % (i + 1), 4.0)
		bd.visible = true
		ship.process_mode = Node.PROCESS_MODE_INHERIT
		bd.process_mode = Node.PROCESS_MODE_INHERIT
		await h.wait(0.8)
		cool(h)
		await measure(h, "ocean, backdrop on %d" % (i + 1), 4.0)
	var rep: Dictionary = report(h)
	var off: float = (avg(rep, "ocean, backdrop hidden 1") + avg(rep, "ocean, backdrop hidden 2") + avg(rep, "ocean, backdrop hidden 3")) / 3.0
	var with: float = (avg(rep, "ocean, backdrop on 1") + avg(rep, "ocean, backdrop on 2") + avg(rep, "ocean, backdrop on 3")) / 3.0
	h.note("added ms a frame (backdrop + far ship on screen)", {"hidden": off, "on": with, "added": with - off,
		"gpu hidden": (avg(rep, "ocean, backdrop hidden 1", "render gpu ms") + avg(rep, "ocean, backdrop hidden 2", "render gpu ms")) * 0.5,
		"gpu on": (avg(rep, "ocean, backdrop on 1", "render gpu ms") + avg(rep, "ocean, backdrop on 2", "render gpu ms")) * 0.5,
		"backdrop process us total": bd.proc_us})
	h.check("it adds under %.1f ms a frame on screen" % MAX_ADDED_MS, with - off < MAX_ADDED_MS, [off, with])
	meter_stop()
	if _Story.has_user_arg("nocut"):
		free_cam()
		return
	# The last chain: the far coil brings the ship forward and under.
	var list: Array = anchors.anchors.duplicate()
	var last: Dictionary = list.pop_back()
	for an in list:
		anchors.dev_break(an["id"], false)
	await h.wait(1.0)
	var home: Vector2 = ship.to_global(ship.ocean_home)
	k.teleport(home + Vector2(-160, -60))
	free_cam()
	var cam = Level.viewports.getPlayerCam(k.playerId)
	cam.targetOffset = Vector2(far.x, band_mid + 40.0) - k.global_position
	h.snap_camera(k)
	await h.wait(1.0)
	cool(h)
	var cut = _LastChain.find()
	anchors.dev_break(last["id"], false)
	await h.frames(2)
	h.check("the last chain: taken over, being brought forward", ship.mode == "carried" and ship._fwd_t >= 0.0 and ship.ocean.z_as_relative, [ship.mode, ship._fwd_t])
	await h.burst("forward", 10, 9)
	await h.until(func(): return ship.forward_done(), 3.0)
	await h.wait(0.1)
	h.check("brought forward to full size, over the lava", is_equal_approx(ship._k, 1.0) and ship.ocean.z_as_relative, [ship._k, ship.ocean.z_as_relative])
	await h.shot("forward_full")
	await h.until(func(): return ship.carrier.visible, 2.0)
	await h.wait(0.5)
	await h.shot("forward_sinking")
	var landed: bool = await h.until(func(): return ship.mode == "dome", 30.0)
	h.check("it stands at the dome, at full size", landed and ship.carrier.scale == Vector2.ONE, [ship.mode, ship.carrier.scale])
	var whats: Array = _Ship.events.map(func(e): return e["what"])
	var handed: Array = _Ship.events.filter(func(e): return e["what"] == "handed")
	h.check("in order: taken, handed over at full size, landed live", whats.find("taken") >= 0 and whats.find("handed") > whats.find("taken") and whats.find("landed") > whats.find("handed")
		and not handed.is_empty() and float(handed[0]["k"]) >= 0.99, _Ship.events)
	var over: bool = await h.until(func(): return cut.step == "done", 30.0)
	h.check("the cutscene is over", over, cut.step)
	cam.targetOffset = Vector2.ZERO
	# The rising lava, over the band.
	k.teleport(Vector2(far.x - 200.0, bd.band_top + 30.0))
	hold_cam(h, Vector2(far.x, band_mid), z0 * 0.8)
	var waited: float = 0.0
	for t in [0.4, 1.4, 2.4]:
		await h.wait(t - waited)
		waited = t
		cool(h)
		await h.shot("rising_%.1fs" % t)
	# The maze up: the ocean drained, the backdrop over the pool, dimmed.
	var maze = _Maze.find()
	if maze != null:
		maze.dev_up()
		await h.until(func(): return _Maze.is_up(), 10.0)
		await h.wait(2.5)
		h.check("drained, the maze up: the backdrop dims", bd._dim > 0.0, bd._dim)
		var mid_y: float = (bd.band_top + Level.map.getTilePos(Vector2(0, int(om["bottom"]))).y) * 0.5
		k.teleport(Vector2(far.x - 200.0, bd.band_top + 30.0))
		maze._refresh_near()
		hold_cam(h, Vector2(far.x, mid_y - 60.0), z0 * 0.55)
		await h.wait(1.0)
		await h.shot("maze_wide")
		hold_cam(h, Vector2(far.x - 150.0, bd.band_top + 60.0), z0 * 1.1)
		maze._refresh_near()
		await h.wait(1.0)
		await h.shot("maze_band")
	free_cam()


# #400: two frames 4 s apart over the far ship and the backdrop round it,
# from the air band's top down to 16 px over the near lava: no pixel may
# change. The lava is foreground and moves: its embers pop up to 14 px off
# the surface, and its flickering light over it (lava_field's glow passes)
# is hidden for the two frames. The changed pixels go red in a diff image.
func still_check(h, far: Vector2) -> void:
	var rects: Array = _Story.view_rects()
	var view: Rect2 = rects[0]
	var world := Rect2(Vector2(far.x - 140.0, bd.band_top + 2.0), Vector2(280.0, bd.lava_y - 16.0 - bd.band_top - 2.0)).intersection(view)
	var glows: Array = [_lava._og, _lava._glow].filter(func(x): return x != null and x.visible)
	for g in glows:
		g.visible = false
	await h.frames(2)
	await RenderingServer.frame_post_draw
	var a: Image = h.get_viewport().get_texture().get_image()
	await h.wait(4.0)
	await RenderingServer.frame_post_draw
	var b: Image = h.get_viewport().get_texture().get_image()
	for g in glows:
		g.visible = true
	var sz := Vector2(a.get_size())
	var p0: Vector2 = (world.position - view.position) / view.size * sz
	var p1: Vector2 = (world.end - view.position) / view.size * sz
	var r := Rect2i(Vector2i(p0.ceil()), Vector2i((p1 - p0).floor()))
	r = r.intersection(Rect2i(Vector2i.ZERO, a.get_size()))
	var diff: Image = b.get_region(r)
	var changed: int = 0
	for y in r.size.y:
		for x in r.size.x:
			var ca: Color = a.get_pixel(r.position.x + x, r.position.y + y)
			var cb: Color = b.get_pixel(r.position.x + x, r.position.y + y)
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.01:
				changed += 1
				diff.set_pixel(x, y, Color(1, 0, 0))
	diff.save_png(h.out_dir.path_join("%03d_still_diff.png" % h.shot_index))
	h.shot_index += 1
	var n: int = r.size.x * r.size.y
	h.note("#400 still region", {"world": world, "px": r, "changed": changed, "of": n})
	h.check("#400: the backdrop and the far ship don't change in 4 s", n > 10000 and changed == 0, [changed, n])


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
