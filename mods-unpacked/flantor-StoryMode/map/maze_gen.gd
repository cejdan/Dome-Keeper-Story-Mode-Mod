extends RefCounted

# The tentacle maze's layout (#370, a real maze since #436; values in
# data/maze.gd). A pure function of the map facts (the ocean's funnel, the boss
# chamber, the two great ocean tentacles' placements) and the run's seed, so
# every peer works out the same maze, and a load or a late join gets it back
# without anything saved.
#
# The shape, in the drained funnel (a V: wide at the top, the chamber under its
# narrow bottom, a lava pool POOL_ROWS deep over the chamber's entries):
#   ribs     horizontal tentacles, rows 4-5 apart: the floors and ceilings of
#            the corridors. A rib row has a gap for every way up through it
#            (often two or three). A stretch of rib that touches the funnel's
#            wall grows out of it; one between two gaps grows out of a wall
#            stalk it crosses.
#   rooms    each corridor's band (the rows clear of both ribs' swing) is cut
#            into rooms CELL_W wide, the walls in columns every corridor
#            shares. A spanning tree over the rooms says which neighbours
#            join: one over the other through a gap, side by side with no wall
#            between. Every other side is closed. The route is laid first, a
#            seeded walk over the rooms (backtracking, never into a room twice)
#            that goes up, sideways and back down a level (MIN_DROPS times)
#            and out through one gap into the top corridor once it is about
#            the target length; then the other rooms grow onto it as a tree,
#            so the route is the tree's one path and every branch off it is a
#            dead end, many of them a gap up that looks like the way on.
#   walls    a short stalk on a closed side between two rooms: from the floor
#            (rock, or the rib under it) up through the rib over it, a row
#            past it. Each gap sits against a wall of the room under it (or
#            the funnel's wall): the wall to wall-jump and claw up through it.
#   giants   the two great ocean tentacles (#364), slumped to a rib row: a
#            wall in every corridor they cross.
#   posts    a short stalk just outside each pair of chamber entries, a row
#            out of the pool: the climb out of the lava for clawing and
#            wall-jumping keepers.
# Tentacles cross (the horror's arms are tangled): every joint is closed for
# good (a wall pokes through the rib over it; a rib roots in a wall).
#
# TREES plans are made (cheap, on the rooms); the best TRIES by their plan
# (route length near the target, drops, dead ends, no chimney: a room passed
# straight up through, one gap over the other) are built and checked on a
# tile grid. A "conservative" grid blocks every cell a body could touch at any
# point of its swing, plus a keeper's half size: what is free there is always
# passable. A "line" grid blocks only each tentacle's rest line: what is
# closed there is always closed. A candidate counts when, on the conservative
# grid, the exit row under the ceiling is reachable from every free cell of the
# lava pool, every free cell a keeper could get into (the line grid's reach
# from the pool) can still get out, no narrow gap joins two otherwise separate
# regions (a leak only some swings open), every gap on the way up has a
# climbable wall beside it (a stalk or the funnel's wall), the route drops back
# MIN_DROPS times and it has MIN_DEAD_ENDS dead ends. The best by score (route
# length near the target, dead ends, drops) wins.
#
# Output (layout(...)): {"ok", "pool_row" (the lava's top row), "tentacles":
# [{kind (rib | wall | giant | post), root (tiles, cell centres are integers),
# angle, len (tiles, root to the tip's end), x / row, base_row / tip_row, w0,
# w1, sweep, share, speed, phase, grow (0..1, the order they burst out in),
# on (a wall: rock | rib), anchor (a rib: wall | stalk)}], "route": [cells,
# pool to exit], "route_len", "target", "drops", "dead_ends", "gaps" (per rib
# row, bottom up), "score", "try", "ribs": [rows], "region": Rect2i}.

const MazeData = preload("res://mods-unpacked/flantor-StoryMode/data/maze.gd")
const TentData = preload("res://mods-unpacked/flantor-StoryMode/data/tentacles.gd")
const LavaData = preload("res://mods-unpacked/flantor-StoryMode/data/lava.gd")

const T := 24.0
const KEEPER_HALF := 0.42      # tiles: a keeper's half size, for the conservative grid
const FREE := 0
const ROCK := 1
const BODY := 2
const NONE := -(1 << 30)     # no column
const GAP_SEP := 3             # solid columns at least between two gaps in a rib row

# --- the funnel -------------------------------------------------------------------------

class Funnel:
	var ceiling: int
	var top: int
	var bottom: int
	var x0: int
	var x1: int
	var rows: Dictionary
	var pool_row: int
	var entries: Array = []      # map columns of the chamber's entries
	var floor_top: int

	func lo(y: int) -> int:
		if y > ceiling and y < top:
			return x0
		return int(rows[y][0]) if rows.has(y) else 1 << 20

	func hi(y: int) -> int:
		if y > ceiling and y < top:
			return x1
		return int(rows[y][1]) if rows.has(y) else -(1 << 20)

	func open(x: int, y: int) -> bool:
		return y > ceiling and y <= bottom and x >= lo(y) and x <= hi(y)

	# The first rock row under column x's open run from the ceiling down.
	func root_row(x: int) -> int:
		var y: int = ceiling + 1
		while y <= bottom and open(x, y):
			y += 1
		return y


static func funnel_of(ocean: Dictionary, chamber: Rect2i) -> Funnel:
	var f := Funnel.new()
	f.ceiling = int(ocean["ceiling"])
	f.top = int(ocean["top"])
	f.bottom = int(ocean["bottom"])
	f.x0 = int(ocean["x0"])
	f.x1 = int(ocean["x1"])
	f.rows = ocean["rows"]
	f.pool_row = f.bottom - MazeData.POOL_ROWS + 1
	f.floor_top = f.bottom + 1
	for col in LavaData.BOSS_CHAMBER_ENTRY:
		f.entries.append(chamber.position.x + int(col))
	return f


# The route length (grid steps) the maze aims for: the old maze's (#370) times
# ROUTE_X.
static func route_target(f: Funnel) -> float:
	var h: float = float(f.bottom - f.ceiling)
	var w: float = float(f.x1 - f.x0 + 1)
	return MazeData.ROUTE_X * (1.45 * h + 0.37 * w)


# --- the layout ----------------------------------------------------------------------

static func layout(ocean: Dictionary, chamber: Rect2i, giants: Array, seed: int) -> Dictionary:
	if ocean.is_empty() or chamber.size == Vector2i.ZERO:
		return {"ok": false}
	var f: Funnel = funnel_of(ocean, chamber)
	var target: float = route_target(f)
	var fails: Dictionary = {}
	var plans: Array = []
	for i in MazeData.TREES:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed, "maze", i])
		var p: Dictionary = _plan(f, giants, rng, target)
		if p.has("fail"):
			fails[p["fail"]] = int(fails.get(p["fail"], 0)) + 1
			continue
		p["try"] = i
		p["rng"] = rng
		plans.append(p)
	# Best plans first; ties by try (stable on every peer).
	plans.sort_custom(func(a, b):
		if absf(float(a["coarse"]) - float(b["coarse"])) > 0.0001:
			return float(a["coarse"]) > float(b["coarse"])
		return int(a["try"]) < int(b["try"]))
	var best: Dictionary = {}
	var last: Array = []
	var last_at = null
	for p: Dictionary in plans.slice(0, MazeData.TRIES):
		var tents: Array = _build(f, p, p["rng"])
		if tents.is_empty():
			fails["loose rib"] = int(fails.get("loose rib", 0)) + 1
			continue
		var ev: Dictionary = evaluate(f, tents)
		if not ev["ok"]:
			fails[ev["why"]] = int(fails.get(ev["why"], 0)) + 1
			last = tents
			if ev.has("at"):
				fails["last at"] = str(ev["at"]) + " ribs " + str(p["ribs"])
				last_at = ev["at"]
			if ev["why"] == "an entry is shut in":
				var cut: Dictionary = _route_cut(f, p, tents)
				fails["last cut"] = str(cut)
				if cut.has("at"):
					last_at = cut["at"]
			continue
		if int(ev["drops"]) < MazeData.MIN_DROPS:
			fails["no drop on the route"] = int(fails.get("no drop on the route", 0)) + 1
			last = tents
			continue
		var ratio: float = float(ev["route_len"]) / target
		ev["score"] = -absf(ratio - 1.0) * 40.0 + 3.0 * float(mini(int(ev["dead_ends"]), 6)) + 4.0 * float(mini(int(ev["drops"]), 3)) + float(p["multi"])
		ev["tentacles"] = tents
		ev["ribs"] = p["ribs"]
		ev["gaps"] = p["gaps"]
		ev["try"] = p["try"]
		ev["target"] = snappedf(target, 0.1)
		if best.is_empty() or float(ev["score"]) > float(best["score"]):
			best = ev
	if best.is_empty():
		return {"ok": false, "fails": fails, "tentacles": last, "plans": plans.size(), "at": last_at}
	best["fails"] = fails
	best["plans"] = plans.size()
	best["pool_row"] = f.pool_row
	best["region"] = Rect2i(f.x0, f.ceiling + 1, f.x1 - f.x0 + 1, f.bottom - f.ceiling)
	_grow_order(best["tentacles"])
	return best


# --- the plan: rooms and the tree -----------------------------------------------------

# One plan: the rib rows, the rooms, the tree over them and every gap's place.
# {"ribs", "levels" (per corridor: {"bounds": [{x, forced, wall, edge}]}),
#  "cells", "edges", "open", "gap_of" (edge -> [g0, g1]), "giants", "posts",
#  "route" (cell ids), "drops", "branches", "multi", "gaps", "coarse"} or
# {"fail": why}.
static func _plan(f: Funnel, giants: Array, rng: RandomNumberGenerator, target: float) -> Dictionary:
	var top_rib: int = f.ceiling + 1 + MazeData.TOP_CLEAR
	var ribs: Array = []
	var r: int = f.pool_row - MazeData.FIRST_RIB
	while r >= top_rib:
		ribs.append(r)
		r -= int(MazeData.RIB_STEP[rng.randi_range(0, MazeData.RIB_STEP.size() - 1)])
	var m: int = ribs.size()
	if m < 3:
		return {"fail": "too few rib rows"}
	# The great tentacles, slumped to a rib row (j): a wall in corridors 0..j.
	var forced: Array = []
	for k in m:
		forced.append([])
	var giant_t: Array = []
	var stalk_xs: Array = []
	for g: Dictionary in giants:
		var ext: float = float(MazeData.GIANT_EXTEND[rng.randi_range(0, MazeData.GIANT_EXTEND.size() - 1)])
		var base_row: int = int(g["base_row"])
		var full: float = float(base_row - int(g["tip_row"]))
		var want: float = float(base_row) - full * ext
		var j: int = 0
		for q in range(0, m - 1):
			if absf(float(ribs[q]) - want) < absf(float(ribs[j]) - want):
				j = q
		var gx: int = int(g["x"])
		var t: Dictionary = _stalk(gx, base_row, int(ribs[j]) - 1, "giant")
		t["sweep"] = TentData.SWEEP_TILES * T
		t["share"] = MazeData.GIANT_SHARE
		t["giant"] = giants.find(g)
		t["full_rows"] = full
		giant_t.append(t)
		stalk_xs.append(gx)
		for k in j + 1:
			if int(ribs[k]) + 1 < base_row:
				forced[k].append(gx)
	# Posts: a short stalk just outside each pair of chamber entries, rising a
	# row out of the pool: something to claw or wall-jump up out of the lava
	# as a keeper leaves the lair (unless a great tentacle stands there).
	var posts: Array = []
	for side in [-1, 1]:
		var px: int = (f.entries.min() - MazeData.ENTRY_GAP - 1) if side < 0 else (f.entries.max() + MazeData.ENTRY_GAP + 1)
		var pr: int = f.root_row(px)
		if _crowded(stalk_xs, px, 4) or pr <= f.pool_row:
			continue
		var post: Dictionary = _stalk(px, pr, f.pool_row - 1, "post")
		if _clear_of_rock(f, post):
			posts.append(post)
			stalk_xs.append(px)
	var post_xs: Array = posts.map(func(p): return int(p["x"]))
	# The rooms of each corridor (level k: under rib row k), then the top
	# corridor (level m), one room: the exit.
	var levels: Array = []
	var cells: Array = []
	var by_level: Array = []
	# The room walls stand in columns shared by every corridor (rooms one over
	# the other line up, so a gap against a wall under it fits the room over
	# it); the great tentacles' columns are among them.
	var gx_all: Array = []
	for t: Dictionary in giant_t:
		gx_all.append(int(t["x"]))
	gx_all.sort()
	var cols: Array = []
	var x: int = f.x0 - 1
	for guard in 400:
		var nf: int = NONE
		for q: int in gx_all:
			if q > x:
				nf = q
				break
		var want: int = x + 1 + rng.randi_range(int(MazeData.CELL_W[0]), int(MazeData.CELL_W[1]))
		if nf != NONE and want >= nf - MazeData.CELL_MIN:
			want = nf
		if want > f.x1 - MazeData.CELL_MIN and want != nf:
			break
		cols.append(want)
		x = want
	for k in m:
		# The corridor's band: the rows a keeper passes clear of both ribs'
		# swing (the floor and the ceiling), where the funnel's sloping walls
		# close it in.
		var lo: int = -(1 << 20)
		var hi: int = 1 << 20
		var y_end: int = (int(ribs[k - 1]) - 2) if k > 0 else (int(ribs[0]) + 3)
		for y in range(int(ribs[k]) + 2, maxi(y_end, int(ribs[k]) + 2) + 1):
			lo = maxi(lo, f.lo(y))
			hi = mini(hi, f.hi(y))
		var bounds: Array = []
		var last_x: int = lo - 1
		for c: int in cols:
			if (forced[k] as Array).has(c):
				bounds.append({"x": c, "forced": true, "wall": {}, "edge": -1})
				last_x = c
				continue
			if c - last_x <= MazeData.CELL_MIN or c >= hi - MazeData.CELL_MIN:
				continue
			var next_f: int = NONE
			for q: int in forced[k]:
				if q > c and (next_f == NONE or q < next_f):
					next_f = q
			if next_f != NONE and next_f - c <= MazeData.CELL_MIN:
				continue
			if k == 0 and _entry_zone(f, c):
				continue
			if _crowded(post_xs, c, 3):
				continue
			# Now and then two rooms are one wide one.
			if rng.randf() < MazeData.MERGE:
				continue
			var w: Dictionary = _wall(f, ribs, k, c)
			if w.is_empty():
				continue
			bounds.append({"x": c, "forced": false, "wall": w, "edge": -1})
			last_x = c
		levels.append({"bounds": bounds})
		var ids: Array = []
		var prev: int = lo - 1
		for bi in bounds.size() + 1:
			var c1: int = (int(bounds[bi]["x"]) - 1) if bi < bounds.size() else hi
			if c1 >= prev + 1:
				ids.append(cells.size())
				cells.append({"k": k, "lo": prev + 1, "hi": c1, "lb": bi - 1, "rb": bi if bi < bounds.size() else -1, "edges": []})
			if bi < bounds.size():
				prev = int(bounds[bi]["x"])
		by_level.append(ids)
	var top_y: int = int(ribs[m - 1]) - 1
	var exit_id: int = cells.size()
	cells.append({"k": m, "lo": f.lo(top_y), "hi": f.hi(top_y), "lb": -1, "rb": -1, "edges": [], "exit": true})
	by_level.append([exit_id])
	# Edges: side by side through a boundary that is not a great tentacle; one
	# over the other where a gap fits against a wall of the lower room.
	var edges: Array = []
	for k in m:
		var ids: Array = by_level[k]
		for i in range(ids.size() - 1):
			var a: Dictionary = cells[ids[i]]
			var bi: int = int(a["rb"])
			if bi < 0 or bool(levels[k]["bounds"][bi]["forced"]):
				continue
			var e: int = edges.size()
			edges.append({"a": ids[i], "b": ids[i + 1], "v": false, "x": int(levels[k]["bounds"][bi]["x"])})
			levels[k]["bounds"][bi]["edge"] = e
			cells[ids[i]]["edges"].append(e)
			cells[ids[i + 1]]["edges"].append(e)
	for k in m:
		var rr: int = ribs[k]
		var gw: int = int(MazeData.GAP_TILES[rng.randi_range(0, MazeData.GAP_TILES.size() - 1)]) + 2
		for li: int in by_level[k]:
			for ui: int in by_level[k + 1]:
				var places: Array = _places(f, levels, cells[li], cells[ui], k, rr, gw)
				if places.is_empty():
					continue
				var e: int = edges.size()
				edges.append({"a": li, "b": ui, "v": true, "row": k, "places": places})
				cells[li]["edges"].append(e)
				cells[ui]["edges"].append(e)
	# The route first: a random walk over the rooms from the one over the
	# chamber's entries, never back into a room it has been in, that goes up,
	# sideways and back down a level (MIN_DROPS times at least) and leaves
	# through a gap into the top corridor once it is about as long as the
	# target. Then the rest of the rooms join it as a tree (a growing tree:
	# from the newest room most of the time, from any room now and then), so
	# every branch off the route is a dead end. A gap's place is fixed as its
	# edge is taken: against a wall of the room under it that then stays
	# closed (a side edge it locks), apart from the other gaps in its row, and
	# not over or under a gap of the same room if that can be helped (a
	# chimney: the route's are counted against the plan).
	var start: int = -1
	for ci: int in by_level[0]:
		if f.entries[0] >= int(cells[ci]["lo"]) and f.entries[0] <= int(cells[ci]["hi"]):
			start = ci
	if start < 0:
		return {"fail": "no room over the entries"}
	var open: Array = []
	open.resize(edges.size())
	open.fill(0)
	var locked: Array = open.duplicate()
	var st: Dictionary = {"open": open, "locked": locked, "gap_of": {}, "row_gaps": [], "floor": {}, "ceil": {}, "cols": []}
	for k in m:
		st["row_gaps"].append([])
		var cs: Dictionary = {}
		for bd: Dictionary in levels[k]["bounds"]:
			cs[int(bd["x"])] = true
		st["cols"].append(cs)
	# No chimney on the route if a walk can be found that way; else one with
	# chimneys (the plan pays for each).
	var st0: Dictionary = st.duplicate(true)
	var pos0 := Vector2(float(int(f.entries[0]) + int(f.entries[f.entries.size() - 1])) * 0.5, float(ribs[0]) + 2.0)
	var wc: Dictionary = {}
	var found: bool = false
	# (A small map may have too few rooms for the target: last, a shorter way.)
	for tryw: Array in [[true, MazeData.WALK_MIN], [false, MazeData.WALK_MIN], [false, MazeData.WALK_MIN * 0.7]]:
		for key in st0:
			st[key] = (st0[key] as Variant).duplicate(true) if st0[key] is Array or st0[key] is Dictionary else st0[key]
		wc = {"f": f, "ribs": ribs, "cells": cells, "edges": edges, "exit": exit_id, "target": target, "rng": rng, "st": st, "strict": tryw[0],
			"walk_min": tryw[1], "budget": MazeData.WALK_BUDGET, "route": [start], "via": {}, "in": {start: true}, "out_e": -1}
		if _walk(wc, start, pos0, float(f.bottom) - pos0.y, 0):
			found = true
			break
	if not found:
		return {"fail": "the route walk found no way"}
	open = st["open"]
	locked = st["locked"]
	var gap_of: Dictionary = st["gap_of"]
	var route: Array = wc["route"]
	var via: Dictionary = wc["via"]
	var in_tree: Dictionary = wc["in"]
	var out_e: int = wc["out_e"]
	var mt: Dictionary = _metrics(f, ribs, cells, edges, gap_of, via, route, gap_of[out_e])
	route.append(exit_id)
	in_tree[exit_id] = true
	# The rest of the rooms join the route as a tree (gaps may make a chimney
	# off the route if nothing else fits). A room nothing can reach stays
	# sealed.
	var active: Array = route.slice(0, route.size() - 1)
	while not active.is_empty():
		var ai: int = active.size() - 1 if rng.randf() < MazeData.NEWEST else rng.randi_range(0, active.size() - 1)
		var c: int = active[ai]
		var cand: Array = []
		var tot: float = 0.0
		for e: int in cells[c]["edges"]:
			var o: int = edges[e]["b"] if edges[e]["a"] == c else edges[e]["a"]
			if in_tree.has(o):
				continue
			cand.append(e)
			tot += _weight(edges[e], c)
		var took: bool = false
		while not cand.is_empty() and not took:
			var pv: float = rng.randf() * tot
			var idx: int = cand.size() - 1
			for q in cand.size():
				pv -= _weight(edges[cand[q]], c)
				if pv <= 0.0:
					idx = q
					break
			var e: int = cand[idx]
			cand.remove_at(idx)
			tot -= _weight(edges[e], c)
			if edges[e]["v"]:
				var places: Array = (edges[e]["places"] as Array).duplicate()
				_shuffle(places, rng)
				var p: Dictionary = _fit_gap(edges[e], places, st)
				if p.is_empty():
					continue
				_take_gap(e, edges[e], p, st)
			else:
				if int(locked[e]) == 1:
					continue
				open[e] = 1
			var n: int = edges[e]["b"] if edges[e]["a"] == c else edges[e]["a"]
			in_tree[n] = true
			active.append(n)
			took = true
		if not took:
			active.remove_at(ai)
	var est: float = float(mt["est"])
	var drops: int = int(mt["drops"])
	var gaps: Array = []
	for k in m:
		gaps.append(gap_of.keys().filter(func(e): return int(edges[e]["row"]) == k).size())
	var on_route: Dictionary = {}
	for c: int in route:
		on_route[c] = true
	var branches: int = 0
	for c: int in route:
		for e: int in cells[c]["edges"]:
			if int(open[e]) == 0:
				continue
			var o: int = edges[e]["b"] if edges[e]["a"] == c else edges[e]["a"]
			if not on_route.has(o):
				branches += 1
	if branches < MazeData.MIN_DEAD_ENDS:
		return {"fail": "too few branches in the plan"}
	var multi: int = gaps.filter(func(n): return int(n) >= 2).size()
	var chimneys: int = int(mt["chimneys"])
	var coarse: float = -absf(est / target - 1.0) * 12.0 + 1.5 * float(mini(drops, 3)) + 0.6 * float(mini(branches, 8)) + 0.4 * float(multi) - 2.0 * float(chimneys)
	return {"ribs": ribs, "levels": levels, "cells": cells, "edges": edges, "open": open, "gap_of": gap_of, "giants": giant_t, "posts": posts,
		"route": route, "drops": drops, "branches": branches, "multi": multi, "gaps": gaps, "est": est, "coarse": coarse, "by_level": by_level, "chimneys": chimneys}



# The first of `places` a gap edge can take now: its wall not open, apart from
# the row's other gaps (GAP_SEP solid columns, or either side of one wall),
# and no chimney (not over a gap into the room under it, nor under a gap out
# of the room over it). {} if none.
static func _fit_gap(edge: Dictionary, places: Array, st: Dictionary, strict: bool = false) -> Dictionary:
	var open: Array = st["open"]
	var row: int = int(edge["row"])
	var cols: Dictionary = st["cols"][row]
	var downs: Array = st["floor"].get(int(edge["a"]), [])
	var ups: Array = st["ceil"].get(int(edge["b"]), [])
	# No chimney if it can be helped (never on the route: `strict`); one if it
	# can't.
	for pass_i in (1 if strict else 2):
		var p: Dictionary = _fit_pass(row, places, st, open, cols, downs + ups if pass_i == 0 else [])
		if not p.is_empty():
			return p
	return {}


static func _fit_pass(row: int, places: Array, st: Dictionary, open: Array, cols: Dictionary, near: Array) -> Dictionary:
	for p: Dictionary in places:
		var g0: int = int(p["g0"])
		var g1: int = int(p["g1"])
		if int(p["need"]) >= 0 and int(open[int(p["need"])]) == 1:
			continue
		var ok: bool = true
		for g: Array in st["row_gaps"][row]:
			var between: int = (int(g[0]) - g1 - 1) if g0 < int(g[0]) else (g0 - int(g[1]) - 1)
			var col: int = (g1 + 1) if g0 < int(g[0]) else (int(g[1]) + 1)
			if between >= GAP_SEP or (between == 1 and cols.has(col)):
				continue
			ok = false
			break
		if ok:
			for d: Array in near:
				if g0 <= int(d[1]) + MazeData.CHIMNEY_SEP and g1 >= int(d[0]) - MazeData.CHIMNEY_SEP:
					ok = false
					break
		if ok:
			return p
	return {}


# Takes gap edge e at place p: open, its wall locked closed, and noted.
static func _take_gap(e: int, edge: Dictionary, p: Dictionary, st: Dictionary) -> void:
	var g: Array = [int(p["g0"]), int(p["g1"])]
	st["open"][e] = 1
	if int(p["need"]) >= 0:
		st["locked"][int(p["need"])] = 1
	st["gap_of"][e] = g
	st["row_gaps"][int(edge["row"])].append(g)
	var a: int = edge["a"]
	var b: int = edge["b"]
	if not st["ceil"].has(a):
		st["ceil"][a] = []
	st["ceil"][a].append(g)
	if not st["floor"].has(b):
		st["floor"][b] = []
	st["floor"][b].append(g)


# The plan's route estimate: grid steps along `path` (rooms from the start)
# and on through the exit gap `exit_g`, and the times it drops a level.
static func _metrics(f: Funnel, ribs: Array, cells: Array, edges: Array, gap_of: Dictionary, via: Dictionary, path: Array, exit_g: Array) -> Dictionary:
	var m: int = ribs.size()
	var travel := func(k: int) -> float:
		return float(ribs[k]) + 2.0 if k < m else float(f.ceiling) + 1.0
	var pos := Vector2(float(int(f.entries[0]) + int(f.entries[f.entries.size() - 1])) * 0.5, float(f.bottom))
	var est: float = absf(travel.call(0) - pos.y)
	pos.y = travel.call(0)
	var drops: int = 0
	var chimneys: int = 0
	var prev: Array = []
	var prev_dir: int = 0
	var steps: Array = []
	for i in range(1, path.size()):
		steps.append([via[path[i]], int(cells[path[i - 1]]["k"]), int(cells[path[i]]["k"])])
	steps.append([-1, m - 1, m])
	for s: Array in steps:
		var e: int = s[0]
		var from_k: int = s[1]
		var to_k: int = s[2]
		if e < 0 or edges[e]["v"]:
			var g: Array = exit_g if e < 0 else gap_of[e]
			var gx: float = float(int(g[0]) + int(g[1])) * 0.5
			est += absf(gx - pos.x) + absf(travel.call(to_k) - travel.call(from_k))
			pos = Vector2(gx, travel.call(to_k))
			var dir: int = signi(to_k - from_k)
			if dir < 0:
				drops += 1
			# Straight on through a room, one gap over the other.
			if not prev.is_empty() and dir == prev_dir and int(g[0]) <= int(prev[1]) + MazeData.CHIMNEY_SEP and int(g[1]) >= int(prev[0]) - MazeData.CHIMNEY_SEP:
				chimneys += 1
			prev = g
			prev_dir = dir
		else:
			var bx: float = float(edges[e]["x"])
			est += absf(bx - pos.x)
			pos.x = bx
			prev = []
	return {"est": est, "drops": drops, "chimneys": chimneys}




# Columns kept free of walls in the bottom corridor: the chamber's entries.
static func _entry_zone(f: Funnel, x: int) -> bool:
	return x >= int(f.entries.min()) - MazeData.ENTRY_GAP - 2 and x <= int(f.entries.max()) + MazeData.ENTRY_GAP + 2


# A wall in corridor k at column x: a stalk from the floor (the rib under it,
# or rock) up through rib row k to a row over it. {} when none fits there.
static func _wall(f: Funnel, ribs: Array, k: int, x: int) -> Dictionary:
	var tip: int = int(ribs[k]) - 1
	var s: Dictionary
	if k > 0 and x >= f.lo(int(ribs[k - 1])) + 1 and x <= f.hi(int(ribs[k - 1])) - 1:
		var rr: int = ribs[k - 1]
		s = {"kind": "wall", "x": x, "base_row": rr, "tip_row": tip, "root": Vector2(float(x), float(rr)), "angle": -PI / 2.0,
			"len": float(rr) - (float(tip) - 0.5), "on": "rib"}
	else:
		var br: int = f.root_row(x)
		if br <= int(ribs[k]) + 3 or (k > 0 and br > int(ribs[k - 1])):
			return {}
		s = _stalk(x, br, tip, "wall")
		s["on"] = "rock"
	s["w0"] = MazeData.WALL_WIDTH[0]
	s["w1"] = MazeData.WALL_WIDTH[1]
	s["sweep"] = MazeData.WALL_SWEEP
	s["share"] = -1.0
	if not _clear_of_rock(f, s):
		return {}
	return s


# Where a gap of width gw in rib row rr can join room L (under) to room U
# (over): against L's left side, or its right (a wall, a great tentacle, or
# the funnel's wall), inside U clear of U's own walls. Each: {g0, g1, need}
# (need: the side edge that must stay closed, -1 none).
static func _places(f: Funnel, levels: Array, L: Dictionary, U: Dictionary, k: int, rr: int, gw: int) -> Array:
	var rl: int = f.lo(rr)
	var rh: int = f.hi(rr)
	var ulo: int = rl
	var uhi: int = rh
	if not U.has("exit"):
		ulo = maxi(rl, int(U["lo"]))
		uhi = mini(rh, int(U["hi"]))
		if int(U["lb"]) >= 0:
			ulo += 2 if bool(levels[k + 1]["bounds"][int(U["lb"])]["forced"]) else 1
		if int(U["rb"]) >= 0:
			uhi -= 2 if bool(levels[k + 1]["bounds"][int(U["rb"])]["forced"]) else 1
	var out: Array = []
	for side in [-1, 1]:
		var bi: int = int(L["lb"]) if side < 0 else int(L["rb"])
		var g0: int
		var g1: int
		var need: int = -1
		var lo_ok: int = ulo
		var hi_ok: int = uhi
		if bi >= 0:
			var b: Dictionary = levels[k]["bounds"][bi]
			var off: int = 2 if bool(b["forced"]) else 1
			if not bool(b["forced"]):
				need = int(b["edge"])
			# The room over it walled in the same column: the wall goes on up
			# past the gap, so the gap may sit right against it there too.
			if not U.has("exit"):
				var ub: int = int(U["lb"]) if side < 0 else int(U["rb"])
				if ub >= 0 and int(levels[k + 1]["bounds"][ub]["x"]) == int(b["x"]):
					if side < 0:
						lo_ok = maxi(rl, int(U["lo"]))
					else:
						hi_ok = mini(rh, int(U["hi"]))
			if side < 0:
				g0 = int(b["x"]) + off
				g1 = g0 + gw - 1
			else:
				g1 = int(b["x"]) - off
				g0 = g1 - gw + 1
		else:
			# The funnel's wall: the gap runs to it.
			if side < 0:
				g0 = rl
				g1 = g0 + gw - 1
			else:
				g1 = rh
				g0 = g1 - gw + 1
		if g0 < lo_ok or g1 > hi_ok:
			continue
		# Over the lower room: at least GAP_TILES of it.
		if mini(g1, int(L["hi"])) - maxi(g0, int(L["lo"])) + 1 < gw - 2:
			continue
		out.append({"g0": g0, "g1": g1, "need": need})
	return out


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


# --- building the plan's tentacles -----------------------------------------------------

# The plan's tentacles: the giants, the posts, a wall on every closed side, and
# the ribs round the gaps. [] when a stretch of rib has nothing to grow from.
static func _build(f: Funnel, p: Dictionary, rng: RandomNumberGenerator) -> Array:
	var tents: Array = []
	for t: Dictionary in p["giants"]:
		tents.append(t.duplicate())
	for t: Dictionary in p["posts"]:
		tents.append(t.duplicate())
	var ribs: Array = p["ribs"]
	var m: int = ribs.size()
	var open: Array = p["open"]
	var levels: Array = p["levels"]
	# Walls on the closed sides; what each rib row can grow from.
	var anchors: Array = []
	for k in m:
		anchors.append([])
	for k in m:
		for b: Dictionary in levels[k]["bounds"]:
			if bool(b["forced"]):
				anchors[k].append(int(b["x"]))
				continue
			if int(b["edge"]) >= 0 and open[int(b["edge"])] == 1:
				continue
			var w: Dictionary = (b["wall"] as Dictionary).duplicate()
			tents.append(w)
			anchors[k].append(int(b["x"]))
			if k > 0 and w["on"] == "rib":
				anchors[k - 1].append(int(b["x"]))
	# The giants poke through the rib row they slumped to.
	for t: Dictionary in p["giants"]:
		for k in m:
			if int(ribs[k]) - 1 == int(t["tip_row"]):
				anchors[k].append(int(t["x"]))
	var edges: Array = p["edges"]
	var gap_of: Dictionary = p["gap_of"]
	for k in m:
		var rr: int = ribs[k]
		var rl: int = f.lo(rr)
		var rh: int = f.hi(rr)
		var gs: Array = []
		for e in gap_of:
			if int(edges[e]["row"]) == k:
				gs.append(gap_of[e])
		gs.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
		var segs: Array = []
		var cur: int = rl
		for g: Array in gs:
			if int(g[0]) - 1 >= cur:
				segs.append([cur, int(g[0]) - 1])
			cur = int(g[1]) + 1
		if cur <= rh:
			segs.append([cur, rh])
		for s: Array in segs:
			var a: int = s[0]
			var b: int = s[1]
			if a == rl:
				tents.append(_rib(f, rr, -1, b))
			elif b == rh:
				tents.append(_rib(f, rr, 1, a))
			else:
				var ax: int = -(1 << 20)
				for x: int in anchors[k]:
					if x >= a and x <= b and absf(float(x) - float(a + b) * 0.5) < absf(float(ax) - float(a + b) * 0.5):
						ax = x
				if ax < a:
					return []
				if ax - a >= 1:
					tents.append(_rib_from(ax, rr, 1, a))
				if b - ax >= 1:
					tents.append(_rib_from(ax, rr, -1, b))
	_close_joints(f, tents, ribs)
	var phase: float = rng.randf() * TAU
	for t: Dictionary in tents:
		phase += 1.7 + rng.randf()
		t["phase"] = fposmod(phase, TAU)
	return tents


# A rib grown out of a wall stalk at column ax (row r) toward to_x: side 1
# (the root on the right, toward the left) or -1 (toward the right).
static func _rib_from(ax: int, r: int, side: int, to_x: int) -> Dictionary:
	var root_x: float = float(ax) + 0.25 * float(side)
	var end_x: float = float(to_x) + (0.5 if side < 0 else -0.5)
	return {"kind": "rib", "row": r, "side": side, "root": Vector2(root_x, float(r)), "angle": 0.0 if side < 0 else PI,
		"len": absf(end_x - root_x), "w0": MazeData.RIB_WIDTH[0] * 0.8, "w1": MazeData.RIB_WIDTH[1], "sweep": MazeData.RIB_SWEEP * 0.6, "share": -1.0, "anchor": "stalk"}


static func _near_entry(f: Funnel, x: int, root: int) -> bool:
	if root < f.floor_top:
		return false
	for e: int in f.entries:
		if absi(x - e) <= MazeData.ENTRY_GAP:
			return true
	return false


static func _crowded(xs: Array, x: int, gap: int) -> bool:
	for o: int in xs:
		if absi(o - x) < gap:
			return true
	return false


# A rib at row `r` out of the left (side -1) or right (1) wall, its body over
# cells up to `to_x`. Root a third of a tile into the wall.
static func _rib(f: Funnel, r: int, side: int, to_x: int) -> Dictionary:
	var wall_edge: float = (float(f.lo(r)) - 0.5) if side < 0 else (float(f.hi(r)) + 0.5)
	var root_x: float = wall_edge + (-0.35 if side < 0 else 0.35)
	var end_x: float = float(to_x) + (0.5 if side < 0 else -0.5)
	return {"kind": "rib", "row": r, "side": side, "root": Vector2(root_x, float(r)), "angle": 0.0 if side < 0 else PI,
		"len": absf(end_x - root_x), "w0": MazeData.RIB_WIDTH[0], "w1": MazeData.RIB_WIDTH[1], "sweep": MazeData.RIB_SWEEP, "share": -1.0, "anchor": "wall"}


# A stalk in column x, rooted in rock row `base_row` (8 px into it), its tip's
# end on the top edge of `tip_row`.
static func _stalk(x: int, base_row: int, tip_row: int, kind: String) -> Dictionary:
	var root_y: float = float(base_row) - 0.5 + 8.0 / T
	var end_y: float = float(tip_row) - 0.5
	return {"kind": kind, "x": x, "base_row": base_row, "tip_row": tip_row, "root": Vector2(float(x), root_y), "angle": -PI / 2.0,
		"len": root_y - end_y, "w0": MazeData.STALK_WIDTH[0], "w1": MazeData.STALK_WIDTH[1], "sweep": MazeData.STALK_SWEEP, "share": -1.0}


# Every row a stalk passes keeps it clear of the funnel's rock by its swing
# and a tile (or it hugs the wall, closer than its own half width): a swing
# never presses a keeper into rock.
static func _clear_of_rock(f: Funnel, s: Dictionary) -> bool:
	var x: int = int(s["x"])
	var span: float = float(s["len"])
	for y in range(int(s["tip_row"]), int(s["base_row"]) - 1):
		var u: float = clampf((float(s["root"].y) - float(y)) / span, 0.0, 1.0)
		var need: float = _sw(s, u) / T + _hw(s, u) / T + 1.0
		var d: float = minf(float(x - f.lo(y)) + 0.5, float(f.hi(y) - x) + 0.5)
		if d < need and d > _hw(s, u) / T + 0.2:
			return false
		if d <= 0.0:
			return false
	return true


# A rib whose tip stops short of a stalk (within the stalk's swing and a
# tile and a half) grows on through it by a tile; a stalk whose tip stops just
# under a rib grows on through it. Every joint is then closed for good.
static func _close_joints(f: Funnel, tents: Array, rib_rows: Array = []) -> void:
	var stalks: Array = tents.filter(func(t): return t["kind"] != "rib")
	var ribs: Array = tents.filter(func(t): return t["kind"] == "rib")
	for rb: Dictionary in ribs:
		var r: int = int(rb["row"])
		var side: int = int(rb["side"])
		var tip_x: float = float(rb["root"].x) - float(side) * float(rb["len"])
		var best: float = INF
		for s: Dictionary in stalks:
			if r < int(s["tip_row"]) - 1 or r >= int(s["base_row"]):
				continue
			var sx: float = float(s["x"])
			# Beyond the tip, toward the gap.
			var ahead: float = (sx - tip_x) * float(-side)
			var u: float = clampf((float(s["root"].y) - float(r)) / float(s["len"]), 0.0, 1.0)
			var reach: float = (_sw(s, u) + _hw(s, u)) / T + 1.5
			if ahead > -0.5 and ahead < reach:
				best = minf(best, ahead)
		if best != INF:
			rb["len"] = float(rb["len"]) + best + 1.0
	for s: Dictionary in stalks:
		var tr: int = int(s["tip_row"])
		var sx: int = int(s["x"])
		for rb: Dictionary in ribs:
			var r: int = int(rb["row"])
			if r >= tr or tr - r > 2:
				continue
			if _rib_covers(rb, float(sx)):
				_set_tip(s, r - 1)
		# Before the ribs are laid: onto the rib rows themselves.
		if ribs.is_empty():
			for r: int in rib_rows:
				if r < tr and tr - r <= 2:
					_set_tip(s, r - 1)


static func _rib_covers(rb: Dictionary, x: float) -> bool:
	var side: int = int(rb["side"])
	var root_x: float = float(rb["root"].x)
	var tip_x: float = root_x - float(side) * float(rb["len"])
	return x >= minf(root_x, tip_x) - 0.5 and x <= maxf(root_x, tip_x) + 0.5


static func _set_tip(s: Dictionary, tip_row: int) -> void:
	s["tip_row"] = tip_row
	s["len"] = float(s["root"].y) - (float(tip_row) - 0.5)


# Half width (px) and swing (px each way) at `u` of the way out (0 root, 1 tip end).
static func _hw(t: Dictionary, u: float) -> float:
	var pad_u: float = 1.0 - (MazeData.PAD_HEIGHT / T) / maxf(1.0, float(t["len"]))
	if u > pad_u:
		return maxf(float(t["w1"]), MazeData.PAD_WIDTH) * 0.5
	return lerpf(float(t["w0"]), float(t["w1"]), clampf(u, 0.0, 1.0)) * 0.5


static func _sw(t: Dictionary, u: float) -> float:
	var share: float = float(t["share"]) if float(t["share"]) >= 0.0 else share_now()
	return float(t["sweep"]) * share * pow(clampf(u, 0.0, 1.0), 1.15) * 1.1


# The maze's swing share and wave speed (the ocean's wake tables at WAKE).
static func share_now() -> float:
	return _stage(TentData.WAKE_SHARE, MazeData.WAKE)


static func speed_now() -> float:
	return _stage(TentData.WAKE_SPEED, MazeData.WAKE)


static func _stage(table: Array, w: float) -> float:
	var i: int = clampi(int(floor(w)), 0, table.size() - 1)
	var j: int = mini(i + 1, table.size() - 1)
	return lerpf(float(table[i]), float(table[j]), clampf(w - float(i), 0.0, 1.0))


# --- the checks ---------------------------------------------------------------------

class Grid:
	var x0: int
	var y0: int
	var w: int
	var h: int
	var cons: PackedByteArray      # FREE / ROCK / BODY
	var line: PackedByteArray

	func idx(x: int, y: int) -> int:
		return (y - y0) * w + (x - x0)

	func inside(x: int, y: int) -> bool:
		return x >= x0 and y >= y0 and x < x0 + w and y < y0 + h


static func grid_of(f: Funnel, tents: Array) -> Grid:
	var g := Grid.new()
	g.x0 = f.x0
	g.y0 = f.ceiling + 1
	g.w = f.x1 - f.x0 + 1
	g.h = f.bottom - f.ceiling
	g.cons = PackedByteArray()
	g.cons.resize(g.w * g.h)
	g.line = PackedByteArray()
	g.line.resize(g.w * g.h)
	for y in range(g.y0, g.y0 + g.h):
		for x in range(g.x0, g.x0 + g.w):
			var v: int = FREE if f.open(x, y) else ROCK
			g.cons[g.idx(x, y)] = v
			g.line[g.idx(x, y)] = v
	for t: Dictionary in tents:
		_raster(g, t)
	return g


static func _raster(g: Grid, t: Dictionary) -> void:
	var root: Vector2 = t["root"]
	var dir := Vector2.from_angle(float(t["angle"]))
	var length: float = float(t["len"])
	var tip: Vector2 = root + dir * length
	var reach: float = (float(t["sweep"]) + 40.0) / T + KEEPER_HALF + 1.0
	var bx0: int = int(floor(minf(root.x, tip.x) - reach))
	var bx1: int = int(ceil(maxf(root.x, tip.x) + reach))
	var by0: int = int(floor(minf(root.y, tip.y) - reach))
	var by1: int = int(ceil(maxf(root.y, tip.y) + reach))
	var nrm := Vector2(-dir.y, dir.x)
	for y in range(by0, by1 + 1):
		for x in range(bx0, bx1 + 1):
			if not g.inside(x, y):
				continue
			var p := Vector2(float(x), float(y)) - root
			var along: float = p.dot(dir)
			var across: float = absf(p.dot(nrm))
			var i: int = g.idx(x, y)
			if along >= -0.5 and along <= length - 0.15 and across <= 0.5:
				if g.line[i] == FREE:
					g.line[i] = BODY
			if along < -0.6 or along > length + KEEPER_HALF:
				continue
			var u: float = clampf(along / length, 0.0, 1.0)
			if across <= (_hw(t, u) + _sw(t, u)) / T + KEEPER_HALF:
				if g.cons[i] == FREE:
					g.cons[i] = BODY


# Breadth-first distances over free cells of `grid` (cons or line) from `starts`.
static func bfs(g: Grid, grid: PackedByteArray, starts: Array) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(g.w * g.h)
	dist.fill(-1)
	var q: Array = []
	for c: Vector2i in starts:
		var i: int = g.idx(c.x, c.y)
		if grid[i] == FREE and dist[i] < 0:
			dist[i] = 0
			q.append(c)
	var head: int = 0
	var dirs: Array = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	while head < q.size():
		var c: Vector2i = q[head]
		head += 1
		var d: int = dist[g.idx(c.x, c.y)]
		for o: Vector2i in dirs:
			var n: Vector2i = c + o
			if not g.inside(n.x, n.y):
				continue
			var j: int = g.idx(n.x, n.y)
			if grid[j] == FREE and dist[j] < 0:
				dist[j] = d + 1
				q.append(n)
	return dist


# Connected regions of free cells: [region per cell (-1 not free), size per region].
static func label(g: Grid, grid: PackedByteArray) -> Array:
	var comp := PackedInt32Array()
	comp.resize(g.w * g.h)
	comp.fill(-1)
	var sizes := PackedInt32Array()
	var stack := PackedInt32Array()
	for i0 in comp.size():
		if grid[i0] != FREE or comp[i0] >= 0:
			continue
		var id: int = sizes.size()
		var n: int = 0
		comp[i0] = id
		stack.append(i0)
		while not stack.is_empty():
			var i: int = stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			n += 1
			var x: int = i % g.w
			for j in [i - 1 if x > 0 else -1, i + 1 if x < g.w - 1 else -1, i - g.w, i + g.w]:
				if j >= 0 and j < comp.size() and grid[j] == FREE and comp[j] < 0:
					comp[j] = id
					stack.append(j)
		sizes.append(n)
	return [comp, sizes]


static func evaluate(f: Funnel, tents: Array) -> Dictionary:
	var g: Grid = grid_of(f, tents)
	# The way in: the pool over each of the chamber's entries.
	var pool: Array = []
	for e: int in f.entries:
		pool.append(Vector2i(e, f.bottom))
	var exits: Array = []
	for x in range(f.x0, f.x1 + 1):
		exits.append(Vector2i(x, f.ceiling + 1))
	var de: PackedInt32Array = bfs(g, g.cons, exits)
	# Out from over every entry.
	var pool_free: int = 0
	for c: Vector2i in pool:
		var i: int = g.idx(c.x, c.y)
		if g.cons[i] != FREE:
			return {"ok": false, "why": "an entry is covered"}
		if de[i] < 0:
			return {"ok": false, "why": "an entry is shut in", "at": c}
		pool_free += 1
	# Every free cell a keeper can get into gets out too.
	var dl: PackedInt32Array = bfs(g, g.line, pool)
	for i in dl.size():
		if dl[i] >= 0 and g.cons[i] == FREE and de[i] < 0:
			return {"ok": false, "why": "pocket with no way out", "at": Vector2i(g.x0 + i % g.w, g.y0 + i / g.w)}
	# No narrow gap joins two separate regions: each region of the line grid
	# holds at most one sizeable region of the conservative grid.
	var cs: Array = label(g, g.cons)
	var ls: Array = label(g, g.line)
	var cc: PackedInt32Array = cs[0]
	var csz: PackedInt32Array = cs[1]
	var lc: PackedInt32Array = ls[0]
	var owner: Dictionary = {}
	for i in cc.size():
		if cc[i] < 0 or csz[cc[i]] < 4 or lc[i] < 0:
			continue
		var o = owner.get(lc[i])
		if o == null:
			owner[lc[i]] = cc[i]
		elif int(o) != cc[i]:
			return {"ok": false, "why": "leak between regions"}
	# The route from the pool to the exit.
	var ds: PackedInt32Array = bfs(g, g.cons, pool)
	var best_exit: int = -1
	for c: Vector2i in exits:
		var i: int = g.idx(c.x, c.y)
		if ds[i] >= 0 and (best_exit < 0 or ds[i] < ds[best_exit]):
			best_exit = i
	if best_exit < 0:
		return {"ok": false, "why": "no route"}
	var route_len: int = ds[best_exit]
	var route: Array = []
	var cur := Vector2i(g.x0 + best_exit % g.w, g.y0 + best_exit / g.w)
	route.append(cur)
	while ds[g.idx(cur.x, cur.y)] > 0:
		var d0: int = ds[g.idx(cur.x, cur.y)]
		for o: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
			var n: Vector2i = cur + o
			if g.inside(n.x, n.y) and ds[g.idx(n.x, n.y)] == d0 - 1:
				cur = n
				break
		route.append(cur)
	route.reverse()
	# Every rib level the route goes up through has a climbable wall beside it.
	var stalks: Array = tents.filter(func(t): return t["kind"] != "rib")
	for k in range(1, route.size()):
		var a: Vector2i = route[k - 1]
		var b: Vector2i = route[k]
		if b.y >= a.y:
			continue
		var r: int = b.y
		if not tents.any(func(t): return t["kind"] == "rib" and int(t["row"]) == r):
			continue
		var gl: int = b.x
		var gr: int = b.x
		while g.inside(gl - 1, r) and g.line[g.idx(gl - 1, r)] == FREE:
			gl -= 1
		while g.inside(gr + 1, r) and g.line[g.idx(gr + 1, r)] == FREE:
			gr += 1
		if not _climbable(f, stalks, gl, gr, r):
			return {"ok": false, "why": "gap with nothing to climb", "at": b}
	# Dead ends: reachable cells off the route, in pockets of some size.
	var off: Dictionary = {}
	for i in ds.size():
		if ds[i] >= 0 and de[i] >= 0 and ds[i] + de[i] > route_len + 6:
			off[Vector2i(g.x0 + i % g.w, g.y0 + i / g.w)] = true
	var dead: int = 0
	var seen: Dictionary = {}
	for c: Vector2i in off:
		if seen.has(c):
			continue
		var stack: Array = [c]
		seen[c] = true
		var n: int = 0
		while not stack.is_empty():
			var p: Vector2i = stack.pop_back()
			n += 1
			for o: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var q: Vector2i = p + o
				if off.has(q) and not seen.has(q):
					seen[q] = true
					stack.append(q)
		if n >= MazeData.DEAD_END_CELLS:
			dead += 1
	if dead < MazeData.MIN_DEAD_ENDS:
		return {"ok": false, "why": "too few dead ends"}
	# Drops: the route goes back down through a rib row (#436). A cell's level
	# is the number of rib rows under it; cells in a rib row don't count.
	var rib_rows: Dictionary = {}
	for t: Dictionary in tents:
		if t["kind"] == "rib":
			rib_rows[int(t["row"])] = true
	var drops: int = 0
	var last_lvl: int = -1
	for c: Vector2i in route:
		if rib_rows.has(c.y):
			continue
		var lvl: int = 0
		for rr: int in rib_rows:
			if rr > c.y:
				lvl += 1
		if last_lvl >= 0 and lvl < last_lvl:
			drops += 1
		last_lvl = lvl
	var score: float = float(route_len) + 14.0 * float(mini(dead, 6))
	var reach: Array = []
	for i in de.size():
		if de[i] >= 0:
			reach.append(Vector2i(g.x0 + i % g.w, g.y0 + i / g.w))
	return {"ok": true, "score": score, "route": route, "route_len": route_len, "dead_ends": dead, "drops": drops, "pool_free": pool_free, "reach": reach}


# The gap gl..gr in rib row `r`: a stalk within 3 columns of it from two rows
# under the row to a row over it, or the funnel's wall within 3 columns there.
static func _climbable(f: Funnel, stalks: Array, gl: int, gr: int, r: int) -> bool:
	for s: Dictionary in stalks:
		var x: int = int(s["x"])
		if x >= gl - 3 and x <= gr + 3 and int(s["tip_row"]) <= r - 1 and int(s["base_row"]) > r + 2:
			return true
	for y in range(r - 2, r + 3):
		if y <= f.ceiling or y > f.bottom:
			continue
		if gl - f.lo(y) <= 3 or f.hi(y) - gr <= 3:
			return true
	return false


# Bottom first: each tentacle's share of the reveal's burst (0 first .. 1 last),
# by how deep it starts, ribs a little after the stalks at their height.
static func _grow_order(tents: Array) -> void:
	var keys: Array = []
	for i in tents.size():
		var t: Dictionary = tents[i]
		var deep: float = float(t["row"]) if t["kind"] == "rib" else float(t["base_row"]) - 0.3 * float(t["base_row"] - t["tip_row"])
		keys.append([deep, i])
	keys.sort_custom(func(a, b): return a[0] > b[0])
	for k in keys.size():
		tents[keys[k][1]]["grow"] = float(k) / maxf(1.0, float(keys.size() - 1))


# How likely the growing tree takes edge `edge` out of room c: sideways 1,
# up UP_WEIGHT, down DOWN_WEIGHT (down more often: the way doubles back).
static func _weight(edge: Dictionary, c: int) -> float:
	if not edge["v"]:
		return 1.0
	return MazeData.UP_WEIGHT if int(edge["a"]) == c else MazeData.DOWN_WEIGHT


# The route walk's: sideways 1, up WALK_UP, down WALK_DOWN until it has
# dropped back MIN_DROPS times, WALK_DOWN_AFTER then.
static func _walk_weight(edge: Dictionary, c: int, drops: int) -> float:
	if not edge["v"]:
		return 1.0
	if int(edge["a"]) == c:
		return MazeData.WALK_UP
	return MazeData.WALK_DOWN if drops < MazeData.MIN_DROPS else MazeData.WALK_DOWN_AFTER


# Playtests: where a plan's route is cut on the conservative grid (the first
# room on it the pool can't reach): {"room", "k", "lo", "hi", "via", "at"}.
static func _route_cut(f: Funnel, p: Dictionary, tents: Array) -> Dictionary:
	var g: Grid = grid_of(f, tents)
	var pool: Array = []
	for e: int in f.entries:
		pool.append(Vector2i(e, f.bottom))
	var d: PackedInt32Array = bfs(g, g.cons, pool)
	var cells: Array = p["cells"]
	var ribs: Array = p["ribs"]
	var prev: int = -1
	for c: int in p["route"]:
		var cell: Dictionary = cells[c]
		var k: int = int(cell["k"])
		var y0: int = (int(ribs[k]) + 1) if k < ribs.size() else (f.ceiling + 1)
		var y1: int = (int(ribs[k - 1]) - 1) if k > 0 else f.bottom
		if k >= ribs.size():
			y1 = int(ribs[k - 1]) - 1
		var hit: bool = false
		for y in range(y0, y1 + 1):
			for x in range(int(cell["lo"]), int(cell["hi"]) + 1):
				if g.inside(x, y) and d[g.idx(x, y)] >= 0:
					hit = true
		if not hit:
			var out: Dictionary = {"room": c, "k": k, "lo": cell["lo"], "hi": cell["hi"], "from": prev}
			for e in (p["gap_of"] as Dictionary):
				var ed: Dictionary = p["edges"][e]
				if (int(ed["a"]) == prev and int(ed["b"]) == c) or (int(ed["b"]) == prev and int(ed["a"]) == c):
					out["gap"] = p["gap_of"][e]
					out["at"] = Vector2i(int(p["gap_of"][e][0]), int(ribs[int(ed["row"])]))
			if not out.has("at"):
				out["at"] = Vector2i(int(cell["lo"]), y0)
			return out
		prev = c
	return {}


# The route walk (depth first, backtracking, at most WALK_BUDGET rooms tried):
# from room `cur` at `pos` (grid steps `walked` so far, `drops` so far) on to
# a gap into the top corridor. Commits each step into c["st"] (restored on a
# step back) and c["route"] / ["via"] / ["in"]; c["out_e"] is the way out.
static func _walk(c: Dictionary, cur: int, pos: Vector2, walked: float, drops: int) -> bool:
	c["budget"] = int(c["budget"]) - 1
	if int(c["budget"]) < 0:
		return false
	var cells: Array = c["cells"]
	var edges: Array = c["edges"]
	var ribs: Array = c["ribs"]
	var m: int = ribs.size()
	var rng: RandomNumberGenerator = c["rng"]
	var target: float = c["target"]
	var ck: int = int(cells[cur]["k"])
	if ck == m - 1 and drops >= MazeData.MIN_DROPS and walked >= target * float(c["walk_min"]):
		for e: int in cells[cur]["edges"]:
			if int(edges[e]["b"]) != int(c["exit"]):
				continue
			var places: Array = (edges[e]["places"] as Array).duplicate()
			_shuffle(places, rng)
			var p: Dictionary = _fit_gap(edges[e], places, c["st"], bool(c["strict"]))
			if not p.is_empty():
				_take_gap(e, edges[e], p, c["st"])
				c["out_e"] = e
				return true
	if walked > target * MazeData.WALK_MAX:
		return false
	# The ways on, in a weighted random order.
	var cand: Array = []
	var ws: Array = []
	for e: int in cells[cur]["edges"]:
		var o: int = edges[e]["b"] if edges[e]["a"] == cur else edges[e]["a"]
		if (c["in"] as Dictionary).has(o) or o == int(c["exit"]):
			continue
		cand.append(e)
		ws.append(_walk_weight(edges[e], cur, drops))
	while not cand.is_empty():
		var tot: float = 0.0
		for w: float in ws:
			tot += w
		var pv: float = rng.randf() * tot
		var idx: int = cand.size() - 1
		for q in cand.size():
			pv -= float(ws[q])
			if pv <= 0.0:
				idx = q
				break
		var e: int = cand[idx]
		cand.remove_at(idx)
		ws.remove_at(idx)
		var st: Dictionary = c["st"]
		var snap: Dictionary = st.duplicate(true)
		if edges[e]["v"]:
			var places: Array = (edges[e]["places"] as Array).duplicate()
			_shuffle(places, rng)
			var p: Dictionary = _fit_gap(edges[e], places, st, bool(c["strict"]))
			if p.is_empty():
				continue
			_take_gap(e, edges[e], p, st)
		else:
			if int(st["locked"][e]) == 1:
				continue
			st["open"][e] = 1
		var n: int = edges[e]["b"] if edges[e]["a"] == cur else edges[e]["a"]
		var npos: Vector2 = pos
		var nwalked: float = walked
		var ndrops: int = drops
		if edges[e]["v"]:
			var g: Array = st["gap_of"][e]
			var gx: float = float(int(g[0]) + int(g[1])) * 0.5
			var ny: float = float(ribs[int(cells[n]["k"])]) + 2.0
			nwalked += absf(gx - pos.x) + absf(ny - pos.y)
			npos = Vector2(gx, ny)
			if int(cells[n]["k"]) < ck:
				ndrops += 1
		else:
			var bx: float = float(edges[e]["x"])
			nwalked += absf(bx - pos.x)
			npos.x = bx
		c["in"][n] = true
		c["via"][n] = e
		c["route"].append(n)
		if _walk(c, n, npos, nwalked, ndrops):
			return true
		c["route"].pop_back()
		c["in"].erase(n)
		c["via"].erase(n)
		for key in snap:
			st[key] = snap[key]
		if int(c["budget"]) < 0:
			return false
	return false
