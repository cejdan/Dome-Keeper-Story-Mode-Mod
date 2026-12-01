extends RefCounted

# Story Mode's own steps in map generation, run after vanilla has placed its
# resources (see extensions/content/map/generation/TileDataGenerator.gd).
# Everything is driven by the generator's seeded RandomNumberGenerator, so a
# seed always gives the same map.

const Minerals = preload("res://mods-unpacked/flantor-StoryMode/data/minerals.gd")
static var _Minerals = Minerals  # calls go through this: lazy_preload makes const-preload calls slow
const MapConfig = preload("res://mods-unpacked/flantor-StoryMode/data/map_config.gd")
static var _MapConfig = MapConfig  # calls go through this: lazy_preload makes const-preload calls slow
const Metal = preload("res://mods-unpacked/flantor-StoryMode/data/metal.gd")
const LavaData = preload("res://mods-unpacked/flantor-StoryMode/data/lava.gd")
const GasData = preload("res://mods-unpacked/flantor-StoryMode/data/gas.gd")
const TentData = preload("res://mods-unpacked/flantor-StoryMode/data/tentacles.gd")
const AnchorData = preload("res://mods-unpacked/flantor-StoryMode/data/anchors.gd")
const TentacleRig = preload("res://mods-unpacked/flantor-StoryMode/map/tentacle_rig.gd")
static var _TentacleRig = TentacleRig  # calls go through this: lazy_preload makes const-preload calls slow

# Special tiles a gate never swallows: gadget, relic, relic switch, power core.
const KEEP_IDS: Array = [3, 4, 6, 7]  # Data.TILE_GADGET, TILE_RELIC, TILE_RELIC_SWITCH, TILE_SUPPLEMENT

const DIRS: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const DIRS8: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]


static func after_resources(gen, map_data, rand: RandomNumberGenerator) -> void:
	# A smaller map (#320) fills fewer rows at the bottom, in step with its depth.
	var root: float = 1.0
	if gen != null and gen.a != null:
		root = float(gen.a.get_meta("story_map_root", 1.0))
	map_data.set_meta("story_map_size", gen.a.get_meta("story_map_size", MapConfig.FULL_MAP_SIZE) if gen != null and gen.a != null else MapConfig.FULL_MAP_SIZE)
	fill_bottom(map_data, _sub_rand(rand, "bottom"), roundi(MapConfig.BOTTOM_FILL_ROWS * root))
	# ... and packs its deposits closer: each biome is worth about root x the
	# full map's (#320), not share x, so the shop's one price list still works.
	place_minerals(map_data, rand, MapConfig.DEPOSITS_PER_1000 / root)
	place_start_bronze(map_data, _sub_rand(rand, "startbronze"))
	remove_gadget_chambers(map_data)
	place_gate(map_data, MapConfig.GATE_BELOW_BIOME, MapConfig.GATE_THICKNESS)
	place_metal(map_data, rand)
	place_pools(map_data, rand)
	# The story's own tiles (#93, #94) go in after metal and pools, each with
	# its own random generator seeded from the map's, so every feature placed
	# with `rand` (minerals, metal, pools, ocean) is the same as without them.
	place_translators(map_data, _sub_rand(rand, "translators"))
	place_bones(map_data, _sub_rand(rand, "bones"))
	place_gate_gold(map_data, _sub_rand(rand, "gategold"))
	place_ocean(map_data, rand)
	# The ocean's two climbable tentacles (#364): no randomness of their own.
	place_tentacles(map_data)
	# Their ten chain anchors (#365): no randomness either.
	place_anchors(map_data)
	# Gas caverns (#201) go in last, with their own generator: nothing above moves.
	place_gas_caverns(map_data, _sub_rand(rand, "gascaverns"))


# A generator of its own for one placement step, seeded from the map's.
static func _sub_rand(rand: RandomNumberGenerator, what: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([rand.seed, what])
	return r


# Any lava pool cell (meta "story_pools") within `gap` tiles of `cell`?
static func _near_pool(pools: Dictionary, cell: Vector2i, gap: int) -> bool:
	for ox in range(-gap, gap + 1):
		for oy in range(-gap, gap + 1):
			if pools.has(cell + Vector2i(ox, oy)):
				return true
	return false


static func _pool_cells(map_data) -> Dictionary:
	var out: Dictionary = {}
	for pool: Array in map_data.get_meta("story_pools", []):
		for c: Vector2i in pool:
			out[c] = true
	return out


# A flat bottom (#149). Vanilla's map is a blob with a ragged, curved bottom,
# and the lava ocean's ceiling sits under its single deepest cell, so almost
# every column ended in border wall above the ocean. Each column whose lowest
# map cell is within MapConfig.BOTTOM_FILL_ROWS of the deepest row is extended
# with B8 rock down to that row, so digging straight down reaches the ocean.
# Side arms that end higher up stay as they are. Runs before the minerals,
# metal and pools, so the new rock gets B8's share of them.
static func fill_bottom(map_data, rand: RandomNumberGenerator, rows: int = MapConfig.BOTTOM_FILL_ROWS) -> int:
	var low: Dictionary = {}   # x -> lowest map row
	var yb: int = -(1 << 20)
	for c: Vector2i in map_data.get_used_biome_cells():
		if map_data.get_biomev(c) < 0:
			continue
		low[c.x] = maxi(int(low.get(c.x, c.y)), c.y)
		yb = maxi(yb, c.y)
	var biome: int = MapConfig.BIOMES - 1
	var added: int = 0
	var xs: Array = low.keys()
	xs.sort()
	for x: int in xs:
		var y0: int = int(low[x])
		if yb - y0 > rows:
			continue
		for y in range(y0 + 1, yb + 1):
			var c := Vector2i(x, y)
			map_data.set_biomev(c, biome)
			map_data.set_resourcev(c, Data.TILE_DIRT_START)
			# B8 is mostly hard rock; a little medium and very hard for texture.
			var r: float = rand.randf()
			map_data.set_hardnessv(c, Data.HARDNESS_MEDIUM if r < 0.3 else Data.HARDNESS_HARD if r < 0.85 else Data.HARDNESS_VERY_HARD)
			added += 1
	map_data.set_meta("story_bottom_fill", added)
	return added


# The lava ocean (#43): added below the generated map, under B8 (biome index 7).
# Rows, top to bottom: one rock ceiling row and OCEAN_AIR_ROWS of open air
# (#149), both as wide as the map's bottom row, so digging down from anywhere
# down there breaks in, and no ocean lies under the border; then OCEAN_ROWS open rows in a rough funnel (#184): full width at
# the top, its two sides sloping down, each with its own curve and bumps, to
# just over the boss chamber at the bottom (the lava field fills them);
# OCEAN_FLOOR_ROWS of
# rock under the funnel's narrow end (just one, and soft, over the chamber);
# and a sealed BOSS_CHAMBER inside rock walls, the map's deepest part. Cells
# beside the funnel are left off the map, so vanilla's border pass, which runs
# after this, walls its sides. The shape has its own seeded generator, so it
# leaves `rand` as it was. Meta: "story_ocean" (top/bottom rows, x0/x1 the
# full width, "rows": y -> [x0, x1] per funnel row, ceiling row) and
# "story_boss_chamber" (Rect2i).
static func place_ocean(map_data, rand: RandomNumberGenerator) -> Dictionary:
	var cells: Array = map_data.get_used_biome_cells()
	var x0: int = 1 << 20
	var x1: int = -(1 << 20)
	var yb: int = -(1 << 20)
	for c: Vector2i in cells:
		x0 = mini(x0, c.x)
		x1 = maxi(x1, c.x)
		yb = maxi(yb, c.y)
	var ch_w: int = LavaData.BOSS_CHAMBER.x
	var ch_h: int = LavaData.BOSS_CHAMBER.y
	var wall: int = LavaData.BOSS_CHAMBER_WALL
	var ch_half: int = ch_w / 2 + wall + LavaData.OCEAN_FUNNEL_BOTTOM_MARGIN
	# No wider than the map's bottom row: the unbroken run of map cells in the
	# deepest row around the middle (#184 review), so every cell over the
	# ocean's top row is mineable rock, never a side arm's overhang or void.
	var bottom_row: Dictionary = {}
	for c: Vector2i in cells:
		if c.y == yb and map_data.get_biomev(c) >= 0:
			bottom_row[c.x] = true
	if not bottom_row.is_empty():
		var mid: int = 0
		if not bottom_row.has(0):
			var keys: Array = bottom_row.keys()
			keys.sort_custom(func(a, b): return absi(a) < absi(b))
			mid = int(keys[0])
		x0 = mid
		while bottom_row.has(x0 - 1):
			x0 -= 1
		x1 = mid
		while bottom_row.has(x1 + 1):
			x1 += 1
	x0 = mini(x0, -ch_half)
	x1 = maxi(x1, ch_half)
	var biome: int = MapConfig.BIOMES - 1
	var ceiling: int = yb + 1
	var top: int = ceiling + 1 + LavaData.OCEAN_AIR_ROWS
	var bottom: int = top + LavaData.OCEAN_ROWS - 1
	var floor_top: int = bottom + 1
	var ch_x0: int = -ch_w / 2
	var ch_y0: int = floor_top + 1   # one soft floor row over the chamber
	var deepest: int = maxi(floor_top + LavaData.OCEAN_FLOOR_ROWS - 1, ch_y0 + ch_h - 1 + wall)
	var rows: Dictionary = _funnel_rows(top, bottom, x0, x1, ch_half, _sub_rand(rand, "funnel"))
	for y in range(ceiling, deepest + 1):
		var rx0: int = x0
		var rx1: int = x1
		if rows.has(y):
			rx0 = int(rows[y][0])
			rx1 = int(rows[y][1])
		elif y > bottom:
			rx0 = maxi(x0, -ch_half)
			rx1 = mini(x1, ch_half)
		for x in range(rx0, rx1 + 1):
			var c := Vector2i(x, y)
			map_data.set_biomev(c, biome)
			if y == ceiling or y > bottom:
				map_data.set_resourcev(c, Data.TILE_DIRT_START)
				map_data.set_hardnessv(c, Data.HARDNESS_HARD)
			else:
				map_data.set_resourcev(c, Data.TILE_EMPTY)
				map_data.set_hardnessv(c, Data.HARDNESS_MEDIUM)
	# The floor right over the chamber is a single soft row.
	for x in range(ch_x0, ch_x0 + ch_w):
		map_data.set_hardnessv(Vector2i(x, floor_top), Data.HARDNESS_VERY_SOFT)
	# The chamber itself.
	for y in range(ch_y0, ch_y0 + ch_h):
		for x in range(ch_x0, ch_x0 + ch_w):
			map_data.set_resourcev(Vector2i(x, y), Data.TILE_EMPTY)
			map_data.set_hardnessv(Vector2i(x, y), Data.HARDNESS_MEDIUM)
	seal_chamber(map_data, Rect2i(ch_x0, ch_y0, ch_w, ch_h), wall)
	var info: Dictionary = {"top": top, "bottom": bottom, "x0": x0, "x1": x1, "rows": rows, "ceiling": ceiling}
	map_data.set_meta("story_ocean", info)
	map_data.set_meta("story_boss_chamber", Rect2i(ch_x0, ch_y0, ch_w, ch_h))
	return info


# The lava ocean's two climbable tentacles (#364): where each rises out of the
# ocean's floor, as meta "story_tentacles", an Array of {x, base_row (the rock
# row it stands on), tip_row (the row its pad's top lines up with),
# segments, side (-1 left, 1 right)}; map/ocean_tentacles.gd builds them.
# Each wants to stand TentData.SPREAD of the ocean's half width out from the
# boss chamber's middle; the nearest column that fits wins, on each side on its
# own (the funnel's sides have their own shapes). A column fits when it is open
# lava or air from the ocean's top down to its base, the tentacle is at least
# MIN_TILES tall, its base keeps ENTRY_GAP columns from every chamber entry,
# and every row it passes has open cells for its full swing at wake 4 (the
# rig's own envelope, map/tentacle_rig.gd) plus its half width and
# MARGIN_TILES, so a swing never pushes a keeper into rock. No randomness: the
# ocean's shape decides.
static func place_tentacles(map_data) -> Array:
	var ocean: Dictionary = map_data.get_meta("story_ocean", {})
	var ch: Rect2i = map_data.get_meta("story_boss_chamber", Rect2i())
	if ocean.is_empty() or ch.size == Vector2i.ZERO:
		return []
	var rows: Dictionary = ocean["rows"]
	var top: int = int(ocean["top"])
	var bottom: int = int(ocean["bottom"])
	var ceiling: int = int(ocean["ceiling"])
	var ox0: int = int(ocean["x0"])
	var ox1: int = int(ocean["x1"])
	var tip_row: int = ceiling + 1 + TentData.TIP_CLEAR_ROWS
	var cx: float = float(ch.position.x) + float(ch.size.x - 1) * 0.5
	var spread: float = TentData.SPREAD * float(ox1 - ox0 + 1) * 0.5
	var entries: Array = []
	for col in LavaData.BOSS_CHAMBER_ENTRY:
		entries.append(ch.position.x + int(col))
	var open := func(c: Vector2i) -> bool:
		if c.y > ceiling and c.y < top:
			return c.x >= ox0 and c.x <= ox1
		return rows.has(c.y) and c.x >= int(rows[c.y][0]) and c.x <= int(rows[c.y][1])
	var out: Array = []
	for side in [-1, 1]:
		var want: float = cx + float(side) * spread
		var xs: Array = []
		for x in range(ox0, ox1 + 1):
			if (float(x) - cx) * float(side) > 0.0:
				xs.append(x)
		# Nearest the wanted column first; on a tie, the one farther out.
		xs.sort_custom(func(a, b):
			var da: float = absf(float(a) - want)
			var db: float = absf(float(b) - want)
			if absf(da - db) > 0.01:
				return da < db
			return absf(float(a) - cx) > absf(float(b) - cx))
		for x: int in xs:
			var p: Dictionary = _fit_tentacle(x, top, bottom, tip_row, entries, open)
			if p.is_empty():
				continue
			p["side"] = side
			out.append(p)
			break
	for p: Dictionary in out:
		p.erase("reach")
	map_data.set_meta("story_tentacles", out)
	return out


# One column's tentacle, or {} when it doesn't fit (see place_tentacles).
# "reach" lists every cell its swing can touch.
static func _fit_tentacle(x: int, top: int, bottom: int, tip_row: int, entries: Array, open: Callable) -> Dictionary:
	for e: int in entries:
		if absi(x - e) <= TentData.ENTRY_GAP:
			return {}
	# The base: the first rock under the column's open run from the top.
	var base_row: int = top
	while base_row <= bottom and open.call(Vector2i(x, base_row)):
		base_row += 1
	if base_row - tip_row < TentData.MIN_TILES:
		return {}
	for y in range(tip_row - TentData.TIP_CLEAR_ROWS, top):
		if not open.call(Vector2i(x, y)):
			return {}
	# As map/ocean_tentacles.gd builds it: the base 8 px into its tile, the
	# pad's top on the tip row's top edge.
	var T: float = 24.0
	var length: float = float(base_row - tip_row) * T + 8.0 - TentData.PAD_HEIGHT
	var n: int = maxi(4, roundi(length / TentData.SEG_LEN))
	var seg_len: float = length / float(n)
	var env: PackedFloat32Array = _TentacleRig.envelope(n, seg_len, TentData.SWEEP_TILES * T, TentData.WAVE_K)
	var reach: Array = []
	for y in range(tip_row, base_row):
		# Heights above the base this row spans.
		var h_hi: float = float(base_row - y) * T + 8.0
		var h_lo: float = h_hi - T
		var j0: int = clampi(int(floor(h_lo / seg_len)), 0, n)
		var j1: int = clampi(int(ceil(h_hi / seg_len)), 0, n)
		var swing: float = 0.0
		for j in range(j0, j1 + 1):
			swing = maxf(swing, env[j])
		var half_w: float = lerpf(TentData.WIDTH_BASE, TentData.WIDTH_TIP, clampf(h_lo / length, 0.0, 1.0)) * 0.5
		if h_hi > length:
			half_w = maxf(half_w, TentData.PAD_WIDTH * 0.5)
		var m: int = ceili((swing * 1.1 + half_w) / T) + TentData.MARGIN_TILES
		for dx in range(-m, m + 1):
			var c := Vector2i(x + dx, y)
			if not open.call(c):
				return {}
			reach.append(c)
	return {"x": x, "base_row": base_row, "tip_row": tip_row, "segments": n, "reach": reach}


# The ten chain anchors (#365, data/anchors.gd): AnchorData.PER_TENTACLE round
# 2 x 2 stones round each ocean tentacle, each tied to it by one chain. Meta
# "story_anchors": an Array of {id (0..9, the bit in the saved record),
# cell (top-left tile), tentacle (index into "story_tentacles"), slot, seg
# (the tentacle segment its chain is tied to, from 1 at the base; == segments
# for the tip)}.
# Each slot wants an anchor AnchorData.HEIGHTS[slot] of the way up its
# tentacle, on the side AnchorData.SIDES[slot] (out toward the map's edge or in
# toward the chamber's middle), as close to the tentacle as fits. A tile of it
# is either open lava or air outside both tentacles' swing reach (which
# already keeps a tile of margin) and the space over their tips, or the
# ocean's own rock wall, floor or
# ceiling (an anchor set into the wall), with at least MIN_OPEN tiles open so
# it shows. It stays off the chamber's entry columns near the bottom, GAP
# tiles from any other anchor and nearer its own tentacle than the other, and
# every keeper can reach it: rock within SUPPORT_TILES (the Beastmaster climbs
# to it) or the tentacle at rest within CLAW_REACH. The band of rows widens
# step by step until one fits; then the other side; the last steps drop the
# support rule. No randomness: the ocean's shape decides, so an old save gets
# the same ones (gamemode/legacy_saves.gd).
static func place_anchors(map_data) -> Array:
	var ocean: Dictionary = map_data.get_meta("story_ocean", {})
	var ch: Rect2i = map_data.get_meta("story_boss_chamber", Rect2i())
	var tents: Array = map_data.get_meta("story_tentacles", [])
	if ocean.is_empty() or ch.size == Vector2i.ZERO or tents.is_empty():
		map_data.set_meta("story_anchors", [])
		return []
	var rows: Dictionary = ocean["rows"]
	var top: int = int(ocean["top"])
	var bottom: int = int(ocean["bottom"])
	var ceiling: int = int(ocean["ceiling"])
	var ox0: int = int(ocean["x0"])
	var ox1: int = int(ocean["x1"])
	var cx: float = float(ch.position.x) + float(ch.size.x - 1) * 0.5
	var entries: Array = []
	for col in LavaData.BOSS_CHAMBER_ENTRY:
		entries.append(ch.position.x + int(col))
	var in_ocean := func(c: Vector2i) -> bool:
		if c.y > ceiling and c.y < top:
			return c.x >= ox0 and c.x <= ox1
		return rows.has(c.y) and c.x >= int(rows[c.y][0]) and c.x <= int(rows[c.y][1])
	# Every open cell either tentacle's swing can reach, and the rows over
	# its tip's swing up to the ceiling (room to get over the top).
	var blocked: Dictionary = {}
	for p: Dictionary in tents:
		var fit: Dictionary = _fit_tentacle(int(p["x"]), top, bottom, int(p["tip_row"]), [], in_ocean)
		for c: Vector2i in fit.get("reach", []):
			blocked[c] = true
			if c.y == int(p["tip_row"]):
				for up in range(1, int(p["tip_row"]) - ceiling + 1):
					blocked[c + Vector2i(0, -up)] = true
	# 1: open, 2: wall rock, 0: neither.
	var kind := func(c: Vector2i) -> int:
		if blocked.has(c):
			return 0
		if in_ocean.call(c):
			return 1 if map_data.get_resourcev(c) == Data.TILE_EMPTY else 0
		if map_data.get_biomev(c) >= 0 and map_data.get_resourcev(c) == Data.TILE_DIRT_START and map_data.get_hardnessv(c) < Data.HARDNESS_INDESTRUCTIBLE:
			return 2
		return 0
	var out: Array = []
	var T: float = 24.0
	# The ship's box (tile edges: x from, x to, the last row it covers).
	var ship_mid: float = float(ch.position.x) + float(ch.size.x) * 0.5
	var ship: Array = [ship_mid - float(AnchorData.SHIP_CLEAR_PX[0]) / T, ship_mid + float(AnchorData.SHIP_CLEAR_PX[1]) / T, top + AnchorData.SHIP_CLEAR_ROWS]
	var ctx: Dictionary = {"kind": kind, "entries": entries, "bottom": bottom, "placed": out, "ship": ship}
	for ti in tents.size():
		var p: Dictionary = tents[ti]
		var x: int = int(p["x"])
		var base_row: int = int(p["base_row"])
		var tip_row: int = int(p["tip_row"])
		var n: int = int(p["segments"])
		var length: float = float(base_row - tip_row) * T + 8.0 - TentData.PAD_HEIGHT
		var seg_len: float = length / float(n)
		ctx["x"] = x
		ctx["ti"] = ti
		var others: Array = []
		for q: Dictionary in tents:
			if int(q["x"]) != x:
				others.append(int(q["x"]))
		ctx["others"] = others
		# "Out" is away from the chamber's middle.
		var out_sign: int = 1 if float(x) >= cx else -1
		for slot in AnchorData.PER_TENTACLE:
			var want: float = float(base_row) - float(AnchorData.HEIGHTS[slot]) * float(base_row - tip_row)
			var side: int = int(AnchorData.SIDES[slot]) * out_sign
			var best: Vector2i = Vector2i.ZERO
			var best_score: float = INF
			# Steps: each band on this side, then on the other; then a wider
			# band on either; then without the same-side spacing (kept apart
			# as far as it goes); last, without the support rule.
			# [band, side, support, spacing]
			var steps: Array = []
			var wide: int = int(AnchorData.BANDS[-1])
			for band in AnchorData.BANDS:
				steps.append([int(band), side, true, true])
			for band in AnchorData.BANDS:
				steps.append([int(band), -side, true, true])
			var widest: int = int(AnchorData.BAND_LAST)
			steps.append_array([[widest, side, true, true], [widest, -side, true, true], [wide, side, true, false], [wide, -side, true, false], [wide, side, false, false], [wide, -side, false, false]])
			ctx["want"] = want
			for st: Array in steps:
				ctx["support"] = st[2]
				ctx["spacing"] = st[3]
				for y in range(int(round(want)) - int(st[0]), int(round(want)) + int(st[0]) + 1):
					for d in range(1, AnchorData.MAX_OUT + 1):
						# The block's columns: d tiles out on that side (its near edge).
						var bx: int = x + d if int(st[1]) > 0 else x - d - (AnchorData.SIZE - 1)
						var at := Vector2i(bx, y)
						var sc: float = _anchor_score(map_data, at, ctx)
						if sc < best_score:
							best_score = sc
							best = at
				if best_score < INF:
					break
			if best_score == INF:
				continue
			# Its chain is tied ATTACH_RISE tiles above the anchor's middle.
			var mid_y: float = float(best.y) + 0.5 * float(AnchorData.SIZE) - 0.5
			var h: float = (float(base_row) - mid_y + AnchorData.ATTACH_RISE) * T
			var seg: int = clampi(int(round(h / seg_len)), 2, n)
			out.append({"id": out.size(), "cell": best, "tentacle": ti, "slot": slot, "seg": seg})
			for c: Vector2i in anchor_cells(best):
				map_data.set_resourcev(c, AnchorData.TILE_ID)
				map_data.set_hardnessv(c, Data.HARDNESS_HARD)
				map_data.set_biomev(c, MapConfig.BIOMES - 1)
	map_data.set_meta("story_anchors", out)
	return out


# The four tiles of the anchor whose top-left tile is `at`.
static func anchor_cells(at: Vector2i) -> Array:
	var out: Array = []
	for dy in AnchorData.SIZE:
		for dx in AnchorData.SIZE:
			out.append(at + Vector2i(dx, dy))
	return out


# How well an anchor at `at` fits (lower is better), or INF. `ctx`: kind
# (cell -> 1 open, 2 wall, 0 neither), entries, bottom, placed, x (its
# tentacle's column), others (the other tentacles' columns), want (the row
# it wants), support (whether the reach rule applies).
static func _anchor_score(map_data, at: Vector2i, ctx: Dictionary) -> float:
	var kind: Callable = ctx["kind"]
	var opens: int = 0
	for c: Vector2i in anchor_cells(at):
		var k: int = kind.call(c)
		if k == 0:
			return INF
		if k == 1:
			opens += 1
		if c.y >= int(ctx["bottom"]) - 6:
			for e: int in ctx["entries"]:
				if absi(c.x - e) <= TentData.ENTRY_GAP:
					return INF
	if opens < AnchorData.MIN_OPEN:
		return INF
	var ship: Array = ctx.get("ship", [])
	if not ship.is_empty() and at.y <= int(ship[2]) and float(at.x + AnchorData.SIZE) > float(ship[0]) and float(at.x) < float(ship[1]):
		return INF
	var x: int = ctx["x"]
	var half: float = 0.5 * float(AnchorData.SIZE) - 0.5
	var mid := Vector2(float(at.x) + half, float(at.y) + half)
	for ox: int in ctx["others"]:
		if absf(mid.x - float(ox)) <= absf(mid.x - float(x)):
			return INF
	var gap: int = AnchorData.GAP + AnchorData.SIZE
	var crowd: float = 0.0
	for a: Dictionary in ctx["placed"]:
		var o: Vector2i = a["cell"]
		if absi(o.x - at.x) < gap and absi(o.y - at.y) < gap:
			return INF
		# On the same side of the same tentacle, a few rows apart, so no
		# chain runs behind another anchor; where nothing else fits, as far
		# apart as it can.
		var dy: int = absi(o.y - at.y)
		if int(a["tentacle"]) == int(ctx["ti"]) and signf(float(o.x - x)) == signf(float(at.x - x)) and dy < AnchorData.SAME_SIDE_ROWS:
			if bool(ctx["spacing"]):
				return INF
			crowd += 6.0 * float(AnchorData.SAME_SIDE_ROWS - dy)
	# Rock (not ocean) within SUPPORT_TILES, or the tentacle at rest in claw reach.
	var near_rock: bool = opens < AnchorData.SIZE * AnchorData.SIZE
	var r: int = AnchorData.SUPPORT_TILES
	if not near_rock:
		for dy in range(-r, AnchorData.SIZE + r):
			for dx in range(-r, AnchorData.SIZE + r):
				# Rock, or off the map (vanilla's border pass walls it later).
				var rc: Vector2i = at + Vector2i(dx, dy)
				var id: int = map_data.get_resourcev(rc)
				if (id != Data.TILE_EMPTY and id != AnchorData.TILE_ID) or map_data.get_biomev(rc) < 0:
					near_rock = true
	var gap_px: float = (absf(mid.x - float(x)) - 0.5 * float(AnchorData.SIZE)) * 24.0 - TentData.WIDTH_BASE * 0.5
	if bool(ctx["support"]) and not near_rock and gap_px > AnchorData.CLAW_REACH:
		return INF
	# Nearer the tentacle and its row is better; a stone more out in the
	# open reads better than one sunk in the wall.
	return absf(mid.x - float(x)) + 1.5 * absf(mid.y - float(ctx["want"])) + float(AnchorData.SIZE * AnchorData.SIZE - opens) + crowd


# The chamber's living stone (#361): its walls and floor (`wall` tiles thick)
# and its roof row are undrillable, as vanilla's own border tiles are, except
# the roof's entry tiles (LavaData.BOSS_CHAMBER_ENTRY), which stay the thin
# crust the player drills through to get in. boss/chamber_stone.gd draws them.
static func seal_chamber(map_data, ch: Rect2i, wall: int) -> void:
	for y in range(ch.position.y - 1, ch.end.y + wall):
		for x in range(ch.position.x - wall, ch.end.x + wall):
			var c := Vector2i(x, y)
			if ch.has_point(c):
				continue
			if y == ch.position.y - 1 and (x - ch.position.x) in LavaData.BOSS_CHAMBER_ENTRY:
				continue
			map_data.set_biomev(c, MapConfig.BIOMES - 1)
			map_data.set_resourcev(c, Data.TILE_BORDER)
			map_data.set_hardnessv(c, Data.HARDNESS_INDESTRUCTIBLE)


# The funnel's columns per row (#184): y -> [x0, x1]. The top two rows span
# x0..x1 (a lava cell with air above and no lava below cools (#41), so a
# narrower second row would crust the top row's ends and keep the sealed ocean
# awake); the bottom row spans ch_half either side of the chamber's middle.
# Between them each side follows its own curve, plus smooth seeded bumps that
# fade out at both ends; a row never goes narrower than the bottom row.
static func _funnel_rows(top: int, bottom: int, x0: int, x1: int, ch_half: int, r: RandomNumberGenerator) -> Dictionary:
	var n: int = bottom - top + 1
	var span: float = maxf(1.0, float(n - 2))
	var sides: Array = []
	for side in 2:
		var curve: float = r.randf_range(float(LavaData.OCEAN_FUNNEL_CURVE[0]), float(LavaData.OCEAN_FUNNEL_CURVE[1]))
		var layers: Array = []
		for l in LavaData.OCEAN_FUNNEL_BUMP.size():
			var pts: Array = []
			for i in n / int(LavaData.OCEAN_FUNNEL_BUMP_ROWS[l]) + 2:
				pts.append(r.randf_range(-1.0, 1.0))
			layers.append(pts)
		sides.append({"curve": curve, "layers": layers})
	var rows: Dictionary = {}
	for k in n:
		var t: float = clampf(float(k - 1) / span, 0.0, 1.0)   # 0 for the top two rows, 1 at the bottom
		var edge: Array = []
		for side in 2:
			var sd: Dictionary = sides[side]
			var reach: float = float(x0 if side == 0 else x1)
			var lo: float = float(-ch_half if side == 0 else ch_half)
			var e: float = lerpf(lo, reach, pow(1.0 - t, float(sd["curve"])))
			# Smooth bumps (cosine between control points), strongest mid-way.
			var bump: float = 0.0
			for l in LavaData.OCEAN_FUNNEL_BUMP.size():
				var pts: Array = sd["layers"][l]
				var f: float = float(k) / int(LavaData.OCEAN_FUNNEL_BUMP_ROWS[l])
				var i: int = int(f)
				var u: float = (1.0 - cos((f - i) * PI)) * 0.5
				bump += lerpf(float(pts[i]), float(pts[i + 1]), u) * float(LavaData.OCEAN_FUNNEL_BUMP[l])
			bump *= sqrt(sin(t * PI))
			e += bump if side == 1 else -bump
			edge.append(int(round(e)))
		rows[top + k] = [clampi(int(edge[0]), x0, -ch_half), clampi(int(edge[1]), ch_half, x1)]
	return rows


# Open lava pools (#42): enclosed caverns in B5 and deeper, carved here as
# open cells and filled brim-full by the lava field when the run starts. Each
# pool is grown from a seeded start by a random walk (sideways twice as often
# as up or down, so wider than tall, with shelves and arms), only through plain
# rock, and keeps POOL_GAP tiles of rock between itself and anything open, any
# special tile, metal, the gate, the border and other pools. Size grows linearly
# with depth. The cells go in map_data's "story_pools" meta (a list of pools).
static func place_pools(map_data, rand: RandomNumberGenerator) -> Array:
	var cells: Array = map_data.get_used_biome_cells()
	cells.sort()
	var y_top: int = 1 << 20
	var y_bottom: int = -(1 << 20)
	var rock: Array = []
	for c: Vector2i in cells:
		if map_data.get_biomev(c) >= LavaData.POOL_START_BIOME:
			y_top = mini(y_top, c.y)
			y_bottom = maxi(y_bottom, c.y)
			if map_data.get_resourcev(c) == Data.TILE_DIRT_START:
				rock.append(c)
	var pools: Array = []
	if rock.is_empty():
		map_data.set_meta("story_pools", pools)
		return pools
	var taken: Dictionary = {}
	var span: float = maxf(1.0, float(y_bottom - y_top))
	var seeds: Array = rock.duplicate()
	_shuffle(seeds, rand)
	var budget: float = 0.0
	for start: Vector2i in seeds:
		var depth: float = clampf(float(start.y - y_top) / span, 0.0, 1.0)
		# Each rock cell adds a little to the budget; a pool spends one unit.
		budget += (1.0 + LavaData.POOL_FREQ_BONUS_AT_BOTTOM * depth) / LavaData.POOL_ROCK_PER_POOL
		if budget < 1.0:
			continue
		if not _pool_cell_ok(map_data, start, taken, {}):
			continue
		var size: int = int(round(lerpf(LavaData.POOL_SIZE_TOP, LavaData.POOL_SIZE_BOTTOM, depth)))
		var pool: Array = [start]
		var mine: Dictionary = {start: true}
		var dirs: Array = [Vector2i(1, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		for attempt in size * 8:
			if pool.size() >= size:
				break
			var from: Vector2i = pool[rand.randi() % pool.size()]
			var n: Vector2i = from + dirs[rand.randi() % dirs.size()]
			if mine.has(n) or not _pool_cell_ok(map_data, n, taken, mine):
				continue
			pool.append(n)
			mine[n] = true
		if pool.size() < 3:
			continue
		budget -= 1.0
		for c: Vector2i in pool:
			map_data.set_resourcev(c, Data.TILE_EMPTY)
			taken[c] = true
		pools.append(pool)
	map_data.set_meta("story_pools", pools)
	return pools


# May cell `c` become part of a pool? It must be plain rock in B5 or deeper,
# with only plain rock (or the pool itself) within POOL_GAP tiles.
static func _pool_cell_ok(map_data, c: Vector2i, taken: Dictionary, mine: Dictionary) -> bool:
	if map_data.get_resourcev(c) != Data.TILE_DIRT_START or map_data.get_biomev(c) < LavaData.POOL_START_BIOME:
		return false
	var g: int = LavaData.POOL_GAP
	for ox in range(-g, g + 1):
		for oy in range(-g, g + 1):
			var n: Vector2i = c + Vector2i(ox, oy)
			if mine.has(n):
				continue
			if taken.has(n) or map_data.get_biomev(n) < 0:
				return false
			# Plain rock and mineral tiles make walls; anything else is too close.
			var r: int = map_data.get_resourcev(n)
			if r != Data.TILE_DIRT_START and _Minerals.by_tile_id(r) == "":
				return false
	return true


# Sealed gas caverns (#201): enclosed caverns from B2 down to above the lava
# ocean, carved here as open cells and filled with gas by the gas field when
# the run starts. Grown like the lava pools (a seeded random walk through
# plain rock, wider than tall), keeping GasData.CAVERN_GAP tiles of rock from
# anything open or special, lava pools included. Called last, with a generator
# of its own, so everything placed before it is where it was. The cells go in
# map_data's "story_gas_caverns" meta (a list of caverns).
static func place_gas_caverns(map_data, rand: RandomNumberGenerator) -> Array:
	var ocean: Dictionary = map_data.get_meta("story_ocean", {})
	var y_limit: int = (int(ocean["ceiling"]) - 3) if not ocean.is_empty() else (1 << 20)
	var cells: Array = map_data.get_used_biome_cells()
	cells.sort()
	var y_top: int = 1 << 20
	var y_bottom: int = -(1 << 20)
	var rock: Array = []
	for c: Vector2i in cells:
		if map_data.get_biomev(c) >= GasData.CAVERN_START_BIOME and c.y < y_limit:
			y_top = mini(y_top, c.y)
			y_bottom = maxi(y_bottom, c.y)
			if map_data.get_resourcev(c) == Data.TILE_DIRT_START:
				rock.append(c)
	var caverns: Array = []
	if rock.is_empty():
		map_data.set_meta("story_gas_caverns", caverns)
		return caverns
	var taken: Dictionary = {}
	var span: float = maxf(1.0, float(y_bottom - y_top))
	var seeds: Array = rock.duplicate()
	_shuffle(seeds, rand)
	var budget: float = 0.0
	for start: Vector2i in seeds:
		var depth: float = clampf(float(start.y - y_top) / span, 0.0, 1.0)
		budget += 1.0 / lerpf(GasData.CAVERN_ROCK_PER_CAVERN[0], GasData.CAVERN_ROCK_PER_CAVERN[1], depth)
		if budget < 1.0:
			continue
		if not _cavern_cell_ok(map_data, start, taken, {}, y_limit):
			continue
		var size: int = int(round(lerpf(GasData.CAVERN_SIZE[0], GasData.CAVERN_SIZE[1], depth)))
		var cavern: Array = [start]
		var mine: Dictionary = {start: true}
		var dirs: Array = [Vector2i(1, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		for attempt in size * 8:
			if cavern.size() >= size:
				break
			var from: Vector2i = cavern[rand.randi() % cavern.size()]
			var n: Vector2i = from + dirs[rand.randi() % dirs.size()]
			if mine.has(n) or not _cavern_cell_ok(map_data, n, taken, mine, y_limit):
				continue
			cavern.append(n)
			mine[n] = true
		if cavern.size() < 3:
			continue
		budget -= 1.0
		for c: Vector2i in cavern:
			map_data.set_resourcev(c, Data.TILE_EMPTY)
			taken[c] = true
		caverns.append(cavern)
	map_data.set_meta("story_gas_caverns", caverns)
	return caverns


# May cell `c` become part of a gas cavern? Plain rock in a gas biome above the
# ocean, with only plain rock or minerals (or the cavern itself) within
# CAVERN_GAP tiles.
static func _cavern_cell_ok(map_data, c: Vector2i, taken: Dictionary, mine: Dictionary, y_limit: int) -> bool:
	if map_data.get_resourcev(c) != Data.TILE_DIRT_START or map_data.get_biomev(c) < GasData.CAVERN_START_BIOME or c.y >= y_limit:
		return false
	var g: int = GasData.CAVERN_GAP
	for ox in range(-g, g + 1):
		for oy in range(-g, g + 1):
			var n: Vector2i = c + Vector2i(ox, oy)
			if mine.has(n):
				continue
			if taken.has(n) or map_data.get_biomev(n) < 0:
				return false
			var r: int = map_data.get_resourcev(n)
			if r != Data.TILE_DIRT_START and _Minerals.by_tile_id(r) == "":
				return false
	return true


# Scatters clumps of metal through the plain rock of the deep biomes
# (MapConfig.METAL_SHARE). Metal replaces only plain rock, never a mineral,
# water, cobalt, the gate or the border, and keeps off cells next to chamber,
# relic or cave tiles. Returns {biome: [rock before, metal placed]}.
static func place_metal(map_data, rand: RandomNumberGenerator) -> Dictionary:
	var rock: Dictionary = {}
	for b: int in MapConfig.METAL_SHARE:
		rock[b] = []
	var cells: Array = map_data.get_used_biome_cells()
	cells.sort()
	for cell: Vector2i in cells:
		var b: int = map_data.get_biomev(cell)
		if rock.has(b) and map_data.get_resourcev(cell) == Data.TILE_DIRT_START and not _near_special(map_data, cell):
			rock[b].append(cell)
	var out: Dictionary = {}
	for b: int in rock:
		var all_rock: int = 0
		for cell: Vector2i in cells:
			if map_data.get_biomev(cell) == b and map_data.get_resourcev(cell) == Data.TILE_DIRT_START:
				all_rock += 1
		var want: int = int(round(float(MapConfig.METAL_SHARE[b]) * all_rock))
		var seeds: Array = rock[b].duplicate()
		_shuffle(seeds, rand)
		var free: Dictionary = {}
		for c: Vector2i in rock[b]:
			free[c] = true
		var placed: int = 0
		for start: Vector2i in seeds:
			if placed >= want:
				break
			if not free.has(start) or _touches_metal(map_data, start, []):
				continue
			var lo: int = int(MapConfig.METAL_CLUMP[0])
			# The last clump may overshoot the share by a tile rather than be a lone tile.
			var size: int = clampi(rand.randi_range(lo, int(MapConfig.METAL_CLUMP[1])), lo, maxi(lo, want - placed))
			var clump: Array = [start]
			free.erase(start)
			for attempt in 30:
				if clump.size() >= size:
					break
				var from: Vector2i = clump[rand.randi() % clump.size()]
				var d: Vector2i = DIRS[rand.randi() % DIRS.size()]
				var n: Vector2i = from + d
				if free.has(n) and not _touches_metal(map_data, n, clump):
					free.erase(n)
					clump.append(n)
			if clump.size() < lo:
				for c: Vector2i in clump:
					free[c] = true
				continue  # no room for a clump here; its cells stay rock
			for c: Vector2i in clump:
				map_data.set_resourcev(c, Metal.TILE_ID)
			placed += clump.size()
		out[b] = [all_rock, placed]
	map_data.set_meta("metal_placed", out)
	return out


# Would `c` touch (4-neighbour) metal already placed outside `clump`? Keeps
# clumps apart, so each stays 2-5 tiles.
static func _touches_metal(map_data, c: Vector2i, clump: Array) -> bool:
	for d: Vector2i in DIRS:
		var n: Vector2i = c + d
		if map_data.get_resourcev(n) == Metal.TILE_ID and not clump.has(n):
			return true
	return false


# Next to (8-neighbour) a gadget, relic, relic switch, power core, nest or cave
# tile, or a cell vanilla keeps for a chamber.
static func _near_special(map_data, cell: Vector2i) -> bool:
	for ox in range(-1, 2):
		for oy in range(-1, 2):
			var r: int = map_data.get_resourcev(cell + Vector2i(ox, oy))
			if (r >= Data.TILE_GADGET and r <= Data.TILE_CAVE) or r == Data.TILE_DIRT_MARK_BLOCKED_FOR_CHAMBER or r == BONES_ID:
				return true
	return false


# Story Mode sells gadgets in the shop and never hides them in chambers (#51):
# vanilla builds a gadget chamber around each gadget tile, so those go back to rock.
# Story Mode has no relic either (#54): Retire Rich is the only way to win, so
# relic and relic switch tiles go back to rock too, and no relic chamber is built.
static func remove_gadget_chambers(map_data) -> int:
	var n: int = 0
	for id: int in [Data.TILE_GADGET, Data.TILE_RELIC, Data.TILE_RELIC_SWITCH]:
		var cells: Array = map_data.get_resource_cells_by_id(id).duplicate()
		for c: Vector2i in cells:
			map_data.set_resourcev(c, Data.TILE_DIRT_START)
		n += cells.size()
	return n


# Lays a metal gate along the boundary under biome index `above` (B3 is 2):
# layer 1 is every cell of a deeper biome that touches (4-neighbour) a cell of
# `above` or shallower, so any path down has to step onto it; each further
# layer is the deeper cells touching the layer before. Whatever was in those
# cells (rock, ore, water, cobalt, holes) becomes gate metal; holes get rock
# hardness so they draw as solid. Returns the gate cells.
static func place_gate(map_data, above: int, thickness: int) -> Array:
	var cells: Array = map_data.get_used_biome_cells()
	var deep: Dictionary = {}
	for cell: Vector2i in cells:
		if map_data.get_biomev(cell) > above and map_data.get_resourcev(cell) != Data.TILE_BORDER:
			deep[cell] = true
	var gate: Dictionary = {}
	var layer: Array = []
	for cell: Vector2i in deep:
		for d: Vector2i in DIRS:
			var n: Vector2i = cell + d
			var nb: int = map_data.get_biomev(n)
			if nb >= 0 and nb <= above:
				layer.append(cell)
				break
	for i in thickness:
		for cell: Vector2i in layer:
			gate[cell] = true
		var next: Array = []
		if i + 1 < thickness:
			for cell: Vector2i in layer:
				for d: Vector2i in DIRS:
					var n: Vector2i = cell + d
					if deep.has(n) and not gate.has(n) and not next.has(n):
						next.append(n)
		layer = next
	var out: Array = gate.keys()
	out.sort()
	var replaced: Dictionary = {}
	var moved: Array = []
	for cell: Vector2i in out:
		var was: int = map_data.get_resourcev(cell)
		replaced[was] = replaced.get(was, 0) + 1
		if KEEP_IDS.has(was):
			moved.append([cell, was])
		map_data.set_resourcev(cell, Metal.GATE_ID)
		if map_data.get_hardnessv(cell) < 0:
			map_data.set_hardnessv(cell, Data.HARDNESS_HARD)
	# Relics, power cores and chamber tiles the wall landed on move to the
	# nearest plain rock below it, so the map keeps them.
	var lost: int = 0
	for m: Array in moved:
		var to = _nearest_plain(map_data, m[0], deep, gate)
		if to == null:
			lost += 1
			continue
		map_data.set_resourcev(to, m[1])
	map_data.set_meta("gate_moved", moved.size() - lost)
	map_data.set_meta("gate_lost", lost)
	# For the map report: what the gate covered, by resource id.
	map_data.set_meta("gate_replaced", replaced)
	return out


# Replaces vanilla's iron with the per-biome mineral mix. Water, cobalt, caves
# and chambers are left exactly where vanilla put them.
static func place_minerals(map_data, rand: RandomNumberGenerator, per_1000: float = MapConfig.DEPOSITS_PER_1000) -> Array:
	for cell: Vector2i in map_data.get_resource_cells_by_id(Data.TILE_IRON):
		map_data.set_resourcev(cell, Data.TILE_DIRT_START)

	# Plain rock cells per biome, in a stable order.
	var rock: Array = []
	var total: Array = []
	for b in MapConfig.BIOMES:
		rock.append([])
		total.append(0)
	var cells: Array = map_data.get_used_biome_cells()
	cells.sort()
	for cell: Vector2i in cells:
		var b: int = clampi(map_data.get_biomev(cell), 0, MapConfig.BIOMES - 1)
		total[b] += 1
		if cell.y >= 2 and map_data.get_resourcev(cell) == Data.TILE_DIRT_START:
			rock[b].append(cell)

	var deposits: Array = []
	var centres: Array = []
	for b in MapConfig.BIOMES:
		var wanted: Array = _deposit_list(b, int(round(per_1000 * total[b] / 1000.0)), rand)
		var candidates: Array = rock[b]
		_shuffle(candidates, rand)
		var next: int = 0
		for mineral: String in wanted:
			var centre = null
			while next < candidates.size():
				var c: Vector2i = candidates[next]
				next += 1
				if map_data.get_resourcev(c) != Data.TILE_DIRT_START:
					continue
				if _too_close(c, centres):
					continue
				centre = c
				break
			if centre == null:
				break
			centres.append(centre)
			var range_: Array = _MapConfig.size_range(mineral, b)
			var size: int = rand.randi_range(int(range_[0]), int(range_[1]))
			var tiles: Array = _grow(map_data, centre, int(Minerals.TABLE[mineral]["tile_id"]), size, rand)
			deposits.append({"mineral": mineral, "biome": b, "centre": centre, "tiles": tiles.size()})
	return deposits


# Bronze by the dome (#186): MapConfig.START_BRONZE_DEPOSITS small deposits
# in plain B1 rock of rows START_BRONZE_ROWS, near column 0, spaced apart.
# Meta "story_start_bronze": [[x, y, tiles], ...].
static func place_start_bronze(map_data, rand: RandomNumberGenerator) -> Array:
	var bronze: int = int(Minerals.TABLE["bronze"]["tile_id"])
	var cands: Array = []
	for y in range(int(MapConfig.START_BRONZE_ROWS[0]), int(MapConfig.START_BRONZE_ROWS[1]) + 1):
		for x in range(-MapConfig.START_BRONZE_REACH, MapConfig.START_BRONZE_REACH + 1):
			var c := Vector2i(x, y)
			if absi(x) >= 2 and map_data.get_biomev(c) == 0 and map_data.get_resourcev(c) == Data.TILE_DIRT_START and not _near_special(map_data, c):
				cands.append(c)
	_shuffle(cands, rand)
	var placed: Array = []
	for c: Vector2i in cands:
		if placed.size() >= MapConfig.START_BRONZE_DEPOSITS:
			break
		if map_data.get_resourcev(c) != Data.TILE_DIRT_START:
			continue
		var far: bool = true
		for p: Array in placed:
			if absi(c.x - int(p[0])) < MapConfig.START_BRONZE_SPACING:
				far = false
		if not far:
			continue
		var size: int = rand.randi_range(int(MapConfig.START_BRONZE_SIZE[0]), int(MapConfig.START_BRONZE_SIZE[1]))
		var tiles: Array = _grow(map_data, c, bronze, size, rand)
		placed.append([c.x, c.y, tiles.size()])
	map_data.set_meta("story_start_bronze", placed)
	return placed


# The minerals of a biome's deposits: the rare extras first, then the mix
# shares turned into whole numbers of deposits (largest remainders, with ties
# and leftovers settled by the seeded dice), in a shuffled order.
static func _deposit_list(biome: int, count: int, rand: RandomNumberGenerator) -> Array:
	var out: Array = []
	var rare: Dictionary = MapConfig.RARE_COUNTS.get(biome, {})
	for mineral: String in rare:
		for i in rand.randi_range(int(rare[mineral][0]), int(rare[mineral][1])):
			out.append(mineral)
	var mix: Dictionary = MapConfig.MIX[biome]
	var weight_sum: float = 0.0
	for mineral: String in mix:
		weight_sum += float(mix[mineral])
	var remainders: Array = []
	var placed: int = 0
	for mineral: String in mix:
		var exact: float = count * float(mix[mineral]) / weight_sum
		var whole: int = int(floor(exact))
		for i in whole:
			out.append(mineral)
		placed += whole
		remainders.append([exact - whole, mineral])
	# Hand out what is left one deposit at a time, each mineral's chance being
	# its remainder, so shares come out right on average across seeds.
	var left: int = count - placed
	while left > 0 and remainders.size() > 0:
		var rsum: float = 0.0
		for r: Array in remainders:
			rsum += float(r[0])
		if rsum <= 0.0:
			break
		var roll: float = rand.randf() * rsum
		for i in remainders.size():
			roll -= float(remainders[i][0])
			if roll <= 0.0:
				out.append(remainders[i][1])
				remainders.remove_at(i)
				break
		left -= 1
	_shuffle(out, rand)
	return out


static func _too_close(c: Vector2i, centres: Array) -> bool:
	for o: Vector2i in centres:
		if Vector2(c - o).length() < MapConfig.DEPOSIT_SPACING:
			return true
	return false


# Grows a deposit from `centre` through plain rock, one neighbouring tile at a
# time, like vanilla's iron clusters. It stays inside the centre's biome, so a
# mineral never spills into a biome whose mix does not have it.
static func _grow(map_data, centre: Vector2i, tile_id: int, size: int, rand: RandomNumberGenerator) -> Array:
	map_data.set_resourcev(centre, tile_id)
	var biome: int = map_data.get_biomev(centre)
	var tiles: Array = [centre]
	for attempt in 60:
		if tiles.size() >= size:
			break
		var from: Vector2i = tiles[rand.randi() % tiles.size()]
		var dirs: Array = DIRS.duplicate()
		_shuffle(dirs, rand)
		for d: Vector2i in dirs:
			var n: Vector2i = from + d
			if map_data.get_resourcev(n) == Data.TILE_DIRT_START and map_data.get_biomev(n) == biome:
				map_data.set_resourcev(n, tile_id)
				tiles.append(n)
				break
	return tiles


static func _shuffle(arr: Array, rand: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rand.randi_range(0, i)
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t


# The closest plain rock cell to `from` among `deep` cells outside `gate`
# (breadth-first through deep cells, so it is on the far side of the wall).
static func _nearest_plain(map_data, from: Vector2i, deep: Dictionary, gate: Dictionary):
	var seen: Dictionary = {from: true}
	var open: Array = [from]
	while open.size() > 0:
		var next: Array = []
		for c: Vector2i in open:
			for d: Vector2i in DIRS:
				var n: Vector2i = c + d
				if seen.has(n) or not deep.has(n):
					continue
				seen[n] = true
				if not gate.has(n) and map_data.get_resourcev(n) == Data.TILE_DIRT_START:
					return n
				next.append(n)
		open = next
	return null


# Translator chambers (#93): one 2x2 of the gadget tile id in each of B2, B4
# and B6 (biome indices 1, 3, 5). Story Mode has no gadget chambers of its own
# any more, so the Map extension turns this id into the translator chamber.
# The block and a 1-tile ring around it must be plain rock or ore, all in the
# biome, so nothing (gate, metal, border, holes, other chambers) touches it,
# and no lava pool may be within POOL_GAP tiles (placed after metal and pools).
# The block sits in the middle half of the biome's depth, within the middle
# 60% of the map's width. Meta "story_translators": [[x, y, biome], ...]
# (top-left cells).
const TRANSLATOR_BIOMES: Array = [1, 3, 5]


# Story items (bones, translators) near the mine's midline (#465): the margin
# each side that leaves MapConfig.STORY_ITEM_MID_SHARE of the map's width.
static func _mid_margin(span: int) -> int:
	return int(span * (1.0 - MapConfig.STORY_ITEM_MID_SHARE) / 2.0)


static func place_translators(map_data, rand: RandomNumberGenerator) -> Array:
	var ore: Dictionary = {Data.TILE_DIRT_START: true, Data.TILE_IRON: true}
	for m: String in Minerals.TABLE:
		ore[int(Minerals.TABLE[m]["tile_id"])] = true
	var ys: Dictionary = {}
	var x0: int = 1 << 20
	var x1: int = -(1 << 20)
	for c: Vector2i in map_data.get_used_biome_cells():
		var b: int = map_data.get_biomev(c)
		if not ys.has(b):
			ys[b] = [c.y, c.y]
		ys[b][0] = mini(ys[b][0], c.y)
		ys[b][1] = maxi(ys[b][1], c.y)
		x0 = mini(x0, c.x)
		x1 = maxi(x1, c.x)
	var span: int = x1 - x0
	var pools: Dictionary = _pool_cells(map_data)
	var placed: Array = []
	for b: int in TRANSLATOR_BIOMES:
		if not ys.has(b):
			continue
		var top: int = ys[b][0] + (ys[b][1] - ys[b][0]) / 4
		var bottom: int = ys[b][1] - (ys[b][1] - ys[b][0]) / 4
		var cands: Array = []
		# Near the midline first (#465), else the old middle 60%.
		for margin: int in [_mid_margin(span), span / 5]:
			for y in range(top, bottom):
				for x in range(x0 + margin, x1 - margin):
					if _translator_fits(map_data, Vector2i(x, y), b, ore, pools):
						cands.append(Vector2i(x, y))
			if not cands.is_empty():
				break
		if cands.is_empty():
			continue
		var at: Vector2i = cands[rand.randi_range(0, cands.size() - 1)]
		for c: Vector2i in [at, at + Vector2i(1, 0), at + Vector2i(0, 1), at + Vector2i(1, 1)]:
			map_data.set_resourcev(c, Data.TILE_GADGET)
		placed.append([at.x, at.y, b])
	map_data.set_meta("story_translators", placed)
	return placed


static func _translator_fits(map_data, at: Vector2i, b: int, ore: Dictionary, pools: Dictionary) -> bool:
	for oy in range(-1, 3):
		for ox in range(-1, 3):
			var c: Vector2i = at + Vector2i(ox, oy)
			if _near_pool(pools, c, LavaData.POOL_GAP - 1):
				return false
			if map_data.get_biomev(c) != b:
				return false
			var r: int = map_data.get_resourcev(c)
			var inner: bool = ox >= 0 and ox <= 1 and oy >= 0 and oy <= 1
			if inner and r != Data.TILE_DIRT_START:
				return false
			if not ore.has(r):
				return false
	return true


# Miner bones (#94): one tile in each biome, B1 to B8, in plain rock with rock or
# ore on all eight sides (so it sits in the rock, not in a cave, the gate or
# metal), no lava pool within POOL_GAP tiles, in the middle half of the biome's
# depth and the middle 70% of the map's width, above the lava ocean.
# Placed after metal and pools. Meta "story_bones": [[x, y, biome], ...].
const BONES_ID := 50


# Gold at the gate (#133): MapConfig.GATE_GOLD_DEPOSITS gold deposits in plain
# rock of the biome over the gate, a few rows above it and in the middle half
# of the map. Meta "story_gate_gold": [[x, y, size], ...] (centre, tiles).
static func place_gate_gold(map_data, rand: RandomNumberGenerator) -> Array:
	var gold: int = int(Minerals.TABLE["gold"]["tile_id"])
	var above: int = MapConfig.GATE_BELOW_BIOME
	var gate_top: Dictionary = {}
	var x0: int = 1 << 20
	var x1: int = -(1 << 20)
	for c: Vector2i in map_data.get_used_biome_cells():
		x0 = mini(x0, c.x)
		x1 = maxi(x1, c.x)
		if map_data.get_resourcev(c) == Metal.GATE_ID:
			gate_top[c.x] = mini(int(gate_top.get(c.x, 1 << 20)), c.y)
	var mid: float = (x0 + x1) / 2.0
	var reach: float = (x1 - x0) / 4.0
	var cands: Array = []
	for x: int in gate_top:
		if absf(x - mid) > reach:
			continue
		for dy in range(1, MapConfig.GATE_GOLD_ROWS + 1):
			var c: Vector2i = Vector2i(x, int(gate_top[x]) - dy)
			if map_data.get_biomev(c) == above and map_data.get_resourcev(c) == Data.TILE_DIRT_START and not _near_special(map_data, c):
				cands.append(c)
	cands.sort()
	_shuffle(cands, rand)
	var placed: Array = []
	for c: Vector2i in cands:
		if placed.size() >= MapConfig.GATE_GOLD_DEPOSITS:
			break
		if map_data.get_resourcev(c) != Data.TILE_DIRT_START:
			continue
		var far: bool = true
		for p: Array in placed:
			if absi(c.x - int(p[0])) < MapConfig.GATE_GOLD_SPACING:
				far = false
		if not far:
			continue
		var size: int = rand.randi_range(int(MapConfig.GATE_GOLD_SIZE[0]), int(MapConfig.GATE_GOLD_SIZE[1]))
		var tiles: Array = _grow(map_data, c, gold, size, rand)
		placed.append([c.x, c.y, tiles.size()])
	map_data.set_meta("story_gate_gold", placed)
	return placed


static func place_bones(map_data, rand: RandomNumberGenerator) -> Array:
	var ore: Dictionary = {Data.TILE_DIRT_START: true, Data.TILE_IRON: true}
	for m: String in Minerals.TABLE:
		ore[int(Minerals.TABLE[m]["tile_id"])] = true
	var ys: Dictionary = {}
	var x0: int = 1 << 20
	var x1: int = -(1 << 20)
	for c: Vector2i in map_data.get_used_biome_cells():
		var b: int = map_data.get_biomev(c)
		if not ys.has(b):
			ys[b] = [c.y, c.y]
		ys[b][0] = mini(ys[b][0], c.y)
		ys[b][1] = maxi(ys[b][1], c.y)
		x0 = mini(x0, c.x)
		x1 = maxi(x1, c.x)
	var span: int = x1 - x0
	var pools: Dictionary = _pool_cells(map_data)
	var placed: Array = []
	for b in range(0, MapConfig.BIOMES):
		if not ys.has(b):
			continue
		var top: int = ys[b][0] + (ys[b][1] - ys[b][0]) / 4
		var bottom: int = ys[b][1] - (ys[b][1] - ys[b][0]) / 4
		var cands: Array = []
		# Near the midline first (#465), else the old middle 70%.
		for margin: int in [_mid_margin(span), span * 3 / 20]:
			for y in range(top, bottom + 1):
				for x in range(x0 + margin, x1 - margin):
					var c: Vector2i = Vector2i(x, y)
					if map_data.get_biomev(c) != b or map_data.get_resourcev(c) != Data.TILE_DIRT_START:
						continue
					var ok: bool = not _near_pool(pools, c, LavaData.POOL_GAP)
					for d: Vector2i in DIRS8:
						if not ore.has(map_data.get_resourcev(c + d)) or map_data.get_biomev(c + d) != b:
							ok = false
					if ok and not _near_special(map_data, c):
						cands.append(c)
			if not cands.is_empty():
				break
		if cands.is_empty():
			continue
		var at: Vector2i = cands[rand.randi_range(0, cands.size() - 1)]
		map_data.set_resourcev(at, BONES_ID)
		placed.append([at.x, at.y, b])
	map_data.set_meta("story_bones", placed)
	return placed
