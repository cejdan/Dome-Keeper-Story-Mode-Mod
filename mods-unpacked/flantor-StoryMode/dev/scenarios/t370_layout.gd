extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# #370: the tentacle maze's layout over many seeds and every map size, without
# starting runs (map/maze_gen.gd). For each map: a layout is found; from every
# free cell of the lava pool the exit under the ceiling is reachable; at least
# MIN_DEAD_ENDS dead ends; every gap on the route has a stalk or wall to climb;
# the route is a real climb (longer than straight up); how long the generator
# took. A picture per size (and of any failure): rock, the always-free cells,
# cells a body may sweep, each tentacle's rest line, the route.

const MapConfig = preload("res://mods-unpacked/flantor-StoryMode/data/map_config.gd")
static var _MapConfig = MapConfig  # calls go through this: lazy_preload makes const-preload calls slow
const MazeGen = preload("res://mods-unpacked/flantor-StoryMode/map/maze_gen.gd")
static var _MazeGen = MazeGen  # calls go through this: lazy_preload makes const-preload calls slow
const MazeData = preload("res://mods-unpacked/flantor-StoryMode/data/maze.gd")

const TIMEOUT := 900
const SIZES: Array = ["regular-small", "regular-medium", "regular-large", "regular-huge"]


func boot() -> Dictionary:
	return {"seed": 12345}


func run(h) -> void:
	h.disable_waves()
	var seeds: int = int(_Story_arg("seeds", "6"))
	var bad: Array = []
	var stats: Array = []
	var maps: int = 0
	var worst_ms: int = 0
	var runs: Array = []
	for size: String in SIZES:
		for s in seeds:
			runs.append([size, 3700 + s, s == 0])
	# The map the other t370 scenarios play.
	runs.append(["regular-huge", 12345, true])
	for run_i: Array in runs:
		if true:
			var size: String = run_i[0]
			var sd: int = run_i[1]
			var s: int = 0 if run_i[2] else 1
			var td = h.generate_map(_MapConfig.make_archetype(size), sd)
			if td == null:
				continue
			maps += 1
			var ocean: Dictionary = td.get_meta("story_ocean", {})
			var ch: Rect2i = td.get_meta("story_boss_chamber", Rect2i())
			var giants: Array = td.get_meta("story_tentacles", [])
			var t0: int = Time.get_ticks_msec()
			var lay: Dictionary = _MazeGen.layout(ocean, ch, giants, sd)
			var ms: int = Time.get_ticks_msec() - t0
			worst_ms = maxi(worst_ms, ms)
			var row: Dictionary = {"size": size, "seed": sd, "ok": lay.get("ok", false), "ms": ms, "width": int(ocean["x1"]) - int(ocean["x0"]) + 1}
			if lay.get("ok", false):
				var kinds: Dictionary = {}
				for t: Dictionary in lay["tentacles"]:
					kinds[t["kind"]] = int(kinds.get(t["kind"], 0)) + 1
				for t: Dictionary in lay["tentacles"]:
					var tip: Vector2 = t["root"] + Vector2.from_angle(float(t["angle"])) * float(t["len"])
					if tip.y < float(ocean["ceiling"]) + 0.5 or t["root"].y < float(ocean["ceiling"]) + 0.5:
						bad.append({"size": size, "seed": sd, "above the ceiling": t})
				row.merge({"route": lay["route_len"], "dead ends": lay["dead_ends"], "try": lay["try"], "tentacles": kinds, "ribs": lay["ribs"].size(),
					"drops": lay["drops"], "gaps per rib row": lay["gaps"], "target": lay["target"], "x old": snappedf(float(lay["route_len"]) / (float(lay["target"]) / MazeData.ROUTE_X), 0.01)})
			else:
				bad.append(row)
			row["fails"] = lay.get("fails", {})
			stats.append(row)
			if s == 0 or not lay.get("ok", false):
				_picture(h, td, lay, "%s_%d" % [size, sd])
			td.queue_free()
	h.note("layouts", stats)
	h.check("a maze layout is found on every map (%d maps)" % maps, bad.is_empty(), bad)
	var routes: Array = stats.filter(func(r): return r["ok"]).map(func(r): return r["route"])
	h.check("every route is a real climb (over 1.6x the funnel's height of 29 rows)", routes.all(func(n): return n > 46), routes)
	var oks: Array = stats.filter(func(r): return r["ok"])
	h.check("every layout has %d+ dead ends" % MazeData.MIN_DEAD_ENDS, oks.all(func(r): return int(r["dead ends"]) >= MazeData.MIN_DEAD_ENDS), oks.map(func(r): return r["dead ends"]))
	# #436: a real maze: the way drops back a level, rib rows with more than one gap.
	h.check("every route drops back a level at least %d time(s)" % MazeData.MIN_DROPS, oks.all(func(r): return int(r["drops"]) >= MazeData.MIN_DROPS), oks.map(func(r): return r["drops"]))
	h.check("every layout has rib rows with two or more gaps (choices, not one gap a level)", oks.all(func(r): return (r["gaps per rib row"] as Array).any(func(n): return int(n) >= 2)), oks.map(func(r): return r["gaps per rib row"]))
	var xs: Array = oks.map(func(r): return r["x old"])
	var mean: float = xs.reduce(func(a, b): return a + float(b), 0.0) / maxf(1.0, float(xs.size()))
	h.note("route length against the old maze's (fit 1.45 x height + 0.37 x width)", {"mean": snappedf(mean, 0.01), "each": xs})
	# The route in grid steps runs longer than the time it takes: ~1.8x the
	# steps came out ~1.4x the bot's climb (t370_climb, #436).
	h.check("routes average 1.4-2.1x the old maze's length in grid steps (aim %.2fx)" % MazeData.ROUTE_X, mean > 1.4 and mean < 2.1, mean)
	h.note("the generator's worst time (ms)", worst_ms)
	# It runs in a background task from the map's start (endgame/maze.gd).
	h.check("the generator takes under 3 s on any map (a background task in play)", worst_ms < 3000, worst_ms)


func _Story_arg(k: String, d: String) -> String:
	return load("res://mods-unpacked/flantor-StoryMode/story.gd").user_arg(k, d)


const S := 8


func _picture(h, td, lay: Dictionary, label: String) -> void:
	var ocean: Dictionary = td.get_meta("story_ocean", {})
	var ch: Rect2i = td.get_meta("story_boss_chamber", Rect2i())
	var f = _MazeGen.funnel_of(ocean, ch)
	var tents: Array = lay.get("tentacles", [])
	var g = _MazeGen.grid_of(f, tents)
	# A failed layout: the cells the pool reaches (always free) drawn lighter.
	var reach := PackedInt32Array()
	if not lay.get("ok", false):
		reach = _MazeGen.bfs(g, g.cons, f.entries.map(func(e): return Vector2i(e, f.bottom)))
	var img := Image.create(g.w * S, (g.h + 3) * S, false, Image.FORMAT_RGB8)
	img.fill(Color(0.08, 0.06, 0.1))
	for y in range(g.y0, g.y0 + g.h + 3):
		for x in range(g.x0, g.x0 + g.w):
			var col := Color(0.2, 0.17, 0.22)
			if y < g.y0 + g.h:
				var i: int = g.idx(x, y)
				if g.cons[i] == _MazeGen.FREE:
					col = Color(0.27, 0.33, 0.5) if y < f.pool_row else Color(0.95, 0.45, 0.1)
					if not reach.is_empty() and reach[i] >= 0:
						col = col.lightened(0.35)
				elif g.cons[i] == _MazeGen.BODY:
					col = Color(0.14, 0.08, 0.2) if y < f.pool_row else Color(0.45, 0.15, 0.08)
				if g.line[i] == _MazeGen.BODY:
					col = Color(0.75, 0.45, 1.0)
			elif ch.has_point(Vector2i(x, y)):
				col = Color(0.35, 0.1, 0.4)
			img.fill_rect(Rect2i((x - g.x0) * S, (y - g.y0) * S, S, S), col)
	for c: Vector2i in lay.get("route", []):
		img.fill_rect(Rect2i((c.x - g.x0) * S + 2, (c.y - g.y0) * S + 2, S - 4, S - 4), Color(0.3, 1.0, 0.5))
	for e: int in f.entries:
		img.fill_rect(Rect2i((e - g.x0) * S, (f.floor_top - g.y0) * S, S, S), Color(0.4, 0.8, 1.0))
	# A failed layout: where its last check failed.
	if lay.get("at") is Vector2i:
		var a: Vector2i = lay["at"]
		img.fill_rect(Rect2i((a.x - g.x0) * S + 1, (a.y - g.y0) * S + 1, S - 2, S - 2), Color(1.0, 0.1, 0.1))
	var path: String = h.out_dir + "/%03d_layout_%s.png" % [h.shot_index, label]
	h.shot_index += 1
	img.save_png(path)
	h.note("picture", path)
