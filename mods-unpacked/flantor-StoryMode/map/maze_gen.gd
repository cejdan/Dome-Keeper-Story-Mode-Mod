extends RefCounted

# The tentacle maze's layout (#370, values in data/maze.gd). A pure function of
# the map facts (the ocean's funnel, the boss chamber, the two great ocean
# tentacles' placements) and the run's seed, so every peer works out the same
# maze, and a load or a late join gets it back without anything saved.
#
# The shape, in the drained funnel (a V: wide at the top, the chamber under its
# narrow bottom, a lava pool POOL_ROWS deep over the chamber's entries):
#   ribs     horizontal tentacles out of the walls, one level every 4-5 rows.
#            Each level has one gap (a rib from each wall with the gap between,
#            or one rib and the gap at the other wall). They are floors to
#            stand on and ceilings to get round.
#   poles    a stalk (a vertical tentacle up from the floor) beside each gap,
#            rising a few rows over its rib: a wall to wall-jump and claw up
#            through the gap. Below, it crosses the lower ribs.
#   dividers more stalks of random heights that cut corridors into pockets.
#   giants   the two great ocean tentacles (#364), slumped to a share of their
#            height: the tallest stalks.
#   posts    a short stalk just outside each pair of chamber entries, a row
#            out of the pool: the climb out of the lava for clawing and
#            wall-jumping keepers.
# Tentacles may cross (the horror's arms are tangled): a rib that ends near a
# stalk is grown on through it, so every joint is closed for good.
#
# Each candidate is checked on a tile grid. A "conservative" grid blocks every
# cell a body could touch at any point of its swing, plus a keeper's half size:
# what is free there is always passable. A "line" grid blocks only each
# tentacle's rest line: what is closed there is always closed. A candidate
# counts when, on the conservative grid, the exit row under the ceiling is
# reachable from every free cell of the lava pool, every free cell a keeper
# could get into (the line grid's reach from the pool) can still get out, no
# narrow gap joins two otherwise separate regions (a leak only some swings
# open), every gap on the way up has a climbable wall beside it (a stalk or the
# funnel's wall), and it has MIN_DEAD_ENDS dead ends. The best of TRIES by
# score (route length and dead ends) wins.
#
# Output (layout(...)): {"ok", "pool_row" (the lava's top row), "tentacles":
# [{kind, root (tiles, cell centres are integers), angle, len (tiles, root to
# the tip's end), x / row, base_row / tip_row, w0, w1, sweep, share, speed,
# phase, grow (0..1, the order they burst out in)}], "route": [cells, pool to
# exit], "dead_ends", "score", "try", "ribs": [rows], "region": Rect2i}.

const MazeData = preload("res://mods-unpacked/flantor-StoryMode/data/maze.gd")
const TentData = preload("res://mods-unpacked/flantor-StoryMode/data/tentacles.gd")
const LavaData = preload("res://mods-unpacked/flantor-StoryMode/data/lava.gd")

const T := 24.0
const KEEPER_HALF := 0.42      # tiles: a keeper's half size, for the conservative grid
const FREE := 0
const ROCK := 1
const BODY := 2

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


# --- the layout ----------------------------------------------------------------------

static func layout(ocean: Dictionary, chamber: Rect2i, giants: Array, seed: int) -> Dictionary:
	if ocean.is_empty() or chamber.size == Vector2i.ZERO:
		return {"ok": false}
	var f: Funnel = funnel_of(ocean, chamber)
	var best: Dictionary = {}
	var fails: Dictionary = {}
	var last: Array = []
	for i in MazeData.TRIES:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed, "maze", i])
		var cand: Dictionary = _candidate(f, giants, rng)
		if cand.has("fail"):
			fails[cand["fail"]] = int(fails.get(cand["fail"], 0)) + 1
			last = cand["tentacles"]
			continue
		var ev: Dictionary = evaluate(f, cand["tentacles"])
		if not ev["ok"]:
			fails[ev["why"]] = int(fails.get(ev["why"], 0)) + 1
			last = cand["tentacles"]
			if ev.has("at"):
				fails["last at"] = str(ev["at"]) + " ribs " + str(cand["ribs"])
			continue
		ev["tentacles"] = cand["tentacles"]
		ev["ribs"] = cand["ribs"]
		ev["try"] = i
		if best.is_empty() or float(ev["score"]) > float(best["score"]):
			best = ev
	if best.is_empty():
		return {"ok": false, "fails": fails, "tentacles": last}
	best["fails"] = fails
	best["pool_row"] = f.pool_row
	best["region"] = Rect2i(f.x0, f.ceiling + 1, f.x1 - f.x0 + 1, f.bottom - f.ceiling)
	_grow_order(best["tentacles"])
	return best


static func _candidate(f: Funnel, giants: Array, rng: RandomNumberGenerator) -> Dictionary:
	var tents: Array = []
	var stalk_xs: Array = []
	var top_rib: int = f.ceiling + 1 + MazeData.TOP_CLEAR
	# The two great tentacles, slumped.
	for g: Dictionary in giants:
		var ext: float = float(MazeData.GIANT_EXTEND[rng.randi_range(0, MazeData.GIANT_EXTEND.size() - 1)])
		var base_row: int = int(g["base_row"])
		var full: float = float(base_row - int(g["tip_row"]))
		var tip_row: int = maxi(base_row - int(round(full * ext)), top_rib)
		var t: Dictionary = _stalk(int(g["x"]), base_row, tip_row, "giant")
		t["sweep"] = TentData.SWEEP_TILES * T
		t["share"] = MazeData.GIANT_SHARE
		t["giant"] = giants.find(g)
		t["full_rows"] = full
		tents.append(t)
		stalk_xs.append(int(g["x"]))
	# Posts: a short stalk just outside each pair of chamber entries, rising a
	# row out of the pool: something to claw or wall-jump up out of the lava
	# as a keeper leaves the lair (unless a great tentacle stands there).
	for side in [-1, 1]:
		var px: int = (f.entries.min() - MazeData.ENTRY_GAP - 1) if side < 0 else (f.entries.max() + MazeData.ENTRY_GAP + 1)
		var pr: int = f.root_row(px)
		if _crowded(stalk_xs, px, 4) or pr <= f.pool_row:
			continue
		var post: Dictionary = _stalk(px, pr, f.pool_row - 1, "post")
		if _clear_of_rock(f, post):
			tents.append(post)
			stalk_xs.append(px)
	# Rib rows, bottom up.
	var ribs: Array = []
	var r: int = f.pool_row - MazeData.FIRST_RIB
	while r >= top_rib:
		ribs.append(r)
		r -= int(MazeData.RIB_STEP[rng.randi_range(0, MazeData.RIB_STEP.size() - 1)])
	# A giant whose tip stops just under a rib row grows on through it.
	_close_joints(f, tents, ribs)
	# The route, bottom up: each gap inside the stretch of corridor the route
	# is in, its pole beyond it (away from where the route comes from), and no
	# stalk across a lower corridor's stretch of the route.
	var spans: Array = []           # per corridor: [x_lo, x_hi] the route crosses
	var cur_lo: int = f.entries.min()
	var cur_hi: int = f.entries.max()
	var gaps: Array = []
	var last_dir: float = 0.0
	for k in ribs.size():
		var rr: int = ribs[k]
		var c_top: int = rr + 1
		var c_bot: int = f.bottom if k == 0 else int(ribs[k - 1]) - 1
		var seg: Array = _segment(f, tents, c_top, c_bot, cur_lo, cur_hi)
		if seg.is_empty():
			return {"tentacles": tents, "ribs": ribs, "fail": "route cut at level %d" % k}
		var a: int = maxi(int(seg[0]), f.lo(rr))
		var b: int = mini(int(seg[1]), f.hi(rr))
		var centre: float = (cur_lo + cur_hi) * 0.5
		var pick: Array = []
		var w: int = int(MazeData.GAP_TILES[rng.randi_range(0, MazeData.GAP_TILES.size() - 1)]) + 2
		var shifts: Array = MazeData.FIRST_GAP_SHIFT if k == 0 else MazeData.GAP_SHIFT
		var want: float = rng.randf_range(float(shifts[0]), float(shifts[1]))
		# Mostly the other way from the last step: the climb zig-zags.
		var flip: float = (-last_dir if rng.randf() < 0.75 else last_dir) if last_dir != 0.0 else (-1.0 if rng.randf() < 0.5 else 1.0)
		var best_cost: float = INF
		for g0_try in range(a, b - w + 2):
			var g0: int = g0_try
			# A gap near a wall goes all the way to it (one rib, the wall to climb).
			if g0 - f.lo(rr) < 3:
				g0 = f.lo(rr)
			if f.hi(rr) - (g0 + w - 1) < 3:
				g0 = f.hi(rr) - w + 1
			if g0 < a or g0 + w - 1 > b:
				continue
			var g1: int = g0 + w - 1
			var mid: float = float(g0 + g1) * 0.5
			# Shift wanted: `want` tiles, either way (the random side a little preferred).
			var cost: float = absf(absf(mid - centre) - want) + (0.0 if (mid - centre) * flip > 0.0 else 2.0) + rng.randf() * 1.5
			if cost >= best_cost:
				continue
			var span: Array = [mini(cur_lo, g0), maxi(cur_hi, g1)]
			# The pole: beyond the gap, away from where the route comes from,
			# unless a stalk already stands there or the gap is at a wall.
			var pole: Dictionary = {}
			var at_wall: bool = g0 == f.lo(rr) or g1 == f.hi(rr)
			if not at_wall:
				var side: int = 1 if mid > centre else -1
				var px: int = g1 + 1 if side > 0 else g0 - 1
				var has_wall: bool = false
				for t: Dictionary in tents:
					if t["kind"] != "rib" and int(t["tip_row"]) <= rr - 1 and int(t["base_row"]) > rr + 2 and (int(t["x"]) - px) * side >= -1 and (int(t["x"]) - px) * side <= 3:
						has_wall = true
				if not has_wall:
					var pr: int = f.root_row(px)
					# A post in the way gives up its place to the pole (which
					# does its job too).
					var xs: Array = stalk_xs.duplicate()
					for t: Dictionary in tents:
						if t["kind"] == "post" and absi(int(t["x"]) - px) < 4:
							xs.erase(int(t["x"]))
					if pr <= rr + 2 or _near_entry(f, px, pr) or _crowded(xs, px, 4):
						continue
					pole = _stalk(px, pr, maxi(top_rib, rr - MazeData.POLE_OVER), "pole")
					if not _clear_of_rock(f, pole):
						continue
					var crosses_route: bool = false
					for j in spans.size():
						var jt: int = int(ribs[j]) + 1
						if pr > jt + 1 and px >= int(spans[j][0]) - 3 and px <= int(spans[j][1]) + 3:
							crosses_route = true
					if crosses_route:
						continue
			best_cost = cost
			pick = [g0, g1, span, pole]
		if pick.is_empty():
			return {"tentacles": tents, "ribs": ribs, "fail": "no gap at level %d" % k}
		spans.append(pick[2])
		gaps.append([pick[0], pick[1]])
		if not (pick[3] as Dictionary).is_empty():
			var px: int = int(pick[3]["x"])
			for t: Dictionary in tents.duplicate():
				if t["kind"] == "post" and absi(int(t["x"]) - px) < 4:
					tents.erase(t)
					stalk_xs.erase(int(t["x"]))
			tents.append(pick[3])
			stalk_xs.append(px)
		last_dir = signf(float(pick[0] + pick[1]) * 0.5 - centre)
		cur_lo = pick[0]
		cur_hi = pick[1]
	for i in ribs.size():
		var rr: int = ribs[i]
		var g: Array = gaps[i]
		if int(g[0]) > f.lo(rr):
			tents.append(_rib(f, rr, -1, int(g[0]) - 1))
		if int(g[1]) < f.hi(rr):
			tents.append(_rib(f, rr, 1, int(g[1]) + 1))
	# Dividers: stalks that cut the corridors' far ends into pockets, never
	# across the route.
	var nd: int = rng.randi_range(int(MazeData.DIVIDERS[0]), int(MazeData.DIVIDERS[1]))
	for i in nd * 4:
		if nd <= 0:
			break
		var x: int = rng.randi_range(f.x0 + 2, f.x1 - 2)
		var br: int = f.root_row(x)
		if br > f.floor_top or br - top_rib < 6 or _near_entry(f, x, br) or _crowded(stalk_xs, x, 5):
			continue
		var above: Array = ribs.filter(func(q): return q < br - 3)
		if above.is_empty():
			continue
		var tr: int = int(above[rng.randi_range(0, above.size() - 1)]) - 1
		var crosses_route: bool = false
		for j in spans.size():
			var c_top: int = int(ribs[j]) + 1
			if tr <= c_top + 1 and br > c_top + 1 and x >= int(spans[j][0]) - 3 and x <= int(spans[j][1]) + 3:
				crosses_route = true
		if crosses_route:
			continue
		var d: Dictionary = _stalk(x, br, maxi(top_rib, tr), "divider")
		if not _clear_of_rock(f, d):
			continue
		tents.append(d)
		stalk_xs.append(x)
		nd -= 1
	_close_joints(f, tents, ribs)
	var phase: float = rng.randf() * TAU
	for t: Dictionary in tents:
		phase += 1.7 + rng.randf()
		t["phase"] = fposmod(phase, TAU)
	return {"tentacles": tents, "ribs": ribs}


# The stretch [lo, hi] of the corridor between rows c_top..c_bot (its upper
# two rows, where the route runs) that holds [from_lo, from_hi]: the walls and
# every stalk across it (with room for its swing) bound it. [] when something
# stands in the way.
static func _segment(f: Funnel, tents: Array, c_top: int, c_bot: int, from_lo: int, from_hi: int) -> Array:
	var lo: int = -(1 << 20)
	var hi: int = 1 << 20
	for y in range(c_top, mini(c_top + 2, c_bot + 1)):
		lo = maxi(lo, f.lo(y))
		hi = mini(hi, f.hi(y))
	for t: Dictionary in tents:
		if t["kind"] == "rib":
			continue
		if int(t["tip_row"]) > c_top + 1 or int(t["base_row"]) <= c_top + 1:
			continue
		var x: int = int(t["x"])
		if x >= from_lo - 2 and x <= from_hi + 2:
			return []
		if x < from_lo:
			lo = maxi(lo, x + 3)
		else:
			hi = mini(hi, x - 3)
	if lo > from_lo or hi < from_hi or hi - lo < 3:
		return []
	return [lo, hi]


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
		"len": absf(end_x - root_x), "w0": MazeData.RIB_WIDTH[0], "w1": MazeData.RIB_WIDTH[1], "sweep": MazeData.RIB_SWEEP, "share": -1.0}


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
			return {"ok": false, "why": "an entry is shut in"}
		pool_free += 1
	# Every free cell a keeper can get into gets out too.
	var dl: PackedInt32Array = bfs(g, g.line, pool)
	for i in dl.size():
		if dl[i] >= 0 and g.cons[i] == FREE and de[i] < 0:
			return {"ok": false, "why": "pocket with no way out"}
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
	var height: int = f.bottom - f.ceiling
	var score: float = float(route_len) + 14.0 * float(mini(dead, 6)) - 0.6 * maxf(0.0, float(route_len) - 4.0 * float(height))
	var reach: Array = []
	for i in de.size():
		if de[i] >= 0:
			reach.append(Vector2i(g.x0 + i % g.w, g.y0 + i / g.w))
	return {"ok": true, "score": score, "route": route, "route_len": route_len, "dead_ends": dead, "pool_free": pool_free, "reach": reach}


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
