extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t347_meter.gd"

# #489: the frame cost of the Suit Blaster on credit's stuck check, with the
# #347 frame meter (vsync off). The keeper drills down through gold in B3 (the
# last biome above the gate) with $0: every gold tile is an event, and with
# the money under $200 each one asks for a live count of the map (at most one
# every COUNT_EVERY_S). Six columns, the check armed and switched off in
# turn (armed, off, ...), WINDOW_S each, with Drill III (no Blaster: that
# would switch the check off). Also the live count's own time on this map
# (huge). Checks: the check's own time (counts x a count's time) is under
# 0.1 ms a frame on average, and the armed windows' frame time is within the
# windows' noise (NOISE_MS) of the switched-off ones.

const Credit = preload("res://mods-unpacked/flantor-StoryMode/credit/credit.gd")
static var _Credit = Credit  # calls go through this: lazy_preload makes const-preload calls slow
const CreditData = preload("res://mods-unpacked/flantor-StoryMode/data/credit.gd")
const TIMEOUT := 300
const WINDOW_S := 10.0
const GOLD := 41
const MAX_ADDED_MS := 0.1
const NOISE_MS := 0.5


func boot() -> Dictionary:
	return {"seed": 12345}


func _top_of_b3(x: int) -> int:
	var td = Level.map.tileData
	for y in range(1, 400):
		if td.get_biomev(Vector2i(x, y)) == CreditData.TOP_BIOME:
			return y
	return -1


func run(h) -> void:
	h.disable_waves()
	Data.apply("team1.inventory.money", 0)
	var credit = _Credit.instance()
	var td = Level.map.tileData
	for n in [1, 2, 3]:
		GameWorld.serverAddUpgrade(h.keeper().playerId + ".drill%d" % n, "team1")
	var cols: Array = [-22, -16, -10, 10, 16, 22]
	var tops: Array = []
	for x: int in cols:
		var y0: int = _top_of_b3(x)
		tops.append(y0)
		for y in range(y0, y0 + 40):
			td.set_resourcev(Vector2i(x, y), GOLD)
		var shaft: Array = []
		for y in range(1, y0):
			shaft.append(Vector2i(x, y))
		await h.reveal(shaft)
		await h.clear_tiles(shaft)
	h.note("columns", {"x": cols, "b3_top": tops})
	await h.wait(1.0)
	meter_start(h)
	var info: Dictionary = {}
	for i in cols.size():
		var on: bool = i % 2 == 0
		if on and not _Credit.armed:
			credit._begin()
		elif not on and _Credit.armed:
			credit._disarm()
		h.keeper().teleport(Level.map.getTilePos(Vector2(cols[i], tops[i] - 1)))
		h.snap_camera()
		await h.wait(0.5)
		var c0: int = credit.counts
		var k0: int = credit.checks
		var y_before: int = h.keeper_tile().y
		var f0: int = Engine.get_process_frames()
		h.down("ui_down")
		await measure(h, ("armed %d" if on else "off %d") % i, WINDOW_S)
		h.up("ui_down")
		info["%d" % i] = {"armed": on, "tiles dug": h.keeper_tile().y - y_before, "events": credit.checks - k0, "counts": credit.counts - c0, "frames": Engine.get_process_frames() - f0}
		if i == 0:
			await h.shot("drilling_b3")
	meter_stop()
	var rep: Dictionary = report(h)
	h.note("windows", info)
	var armed_ms: float = (avg(rep, "armed 0") + avg(rep, "armed 2") + avg(rep, "armed 4")) / 3.0
	var off_ms: float = (avg(rep, "off 1") + avg(rep, "off 3") + avg(rep, "off 5")) / 3.0
	h.note("armed vs off (avg frame ms)", {"armed": armed_ms, "off": off_ms, "added": armed_ms - off_ms})
	h.check("the keeper mined gold in every window", info.values().all(func(w): return int(w["tiles dug"]) >= 3), info)
	h.check("armed windows counted the map", [0, 2, 4].all(func(i): return int(info["%d" % i]["counts"]) >= 1), info)
	h.check("off windows counted nothing", [1, 3, 5].all(func(i): return int(info["%d" % i]["counts"]) == 0), info)
	h.check("still not stuck (the map is full)", _Credit.state() == "", _Credit.state())
	var us: Array = []
	for i in 30:
		us.append(int(_Credit.count()["usec"]))
		await h.frames(1)
	us.sort()
	h.note("live count, whole huge map (usec)", {"median": us[15], "p90": us[27], "max": us[29]})
	var counts: int = 0
	var frames: int = 0
	for i in [0, 2, 4]:
		counts += int(info["%d" % i]["counts"])
		frames += int(info["%d" % i]["frames"])
	var own_ms: float = counts * us[15] / 1000.0 / maxf(1.0, frames)
	h.note("the check's own time, armed windows", {"counts": counts, "frames": frames, "ms per frame": own_ms})
	h.check("the check's own time is under %.1f ms a frame" % MAX_ADDED_MS, own_ms < MAX_ADDED_MS, own_ms)
	h.check("armed frames within the noise of off ones (%.1f ms)" % NOISE_MS, armed_ms - off_ms < NOISE_MS, [armed_ms, off_ms])
