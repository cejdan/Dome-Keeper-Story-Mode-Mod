extends RefCounted

# A scripted player for the #370 maze (dev only): finds the way from the
# lair through the maze on the generator's grid (map/maze_gen.gd, the cells
# that are free at every swing) and follows it by real input, per keeper:
#   keeper1, keeper2  fly (no gravity in the mine): up, down, left, right
#                     toward the next waypoint;
#   keeper4           the same keys; the claws find their grip;
#   keeper3           hook and wall-jump (see _infiltrator).
# run_route(tick, timeout) -> {reached, stage, waypoint, of, seconds, ...};
# fly_home(tick, timeout): up the t369 way to the dome.

const MazeGen = preload("res://mods-unpacked/flantor-StoryMode/map/maze_gen.gd")
static var _MazeGen = MazeGen  # calls go through this: lazy_preload makes const-preload calls slow
const LavaData = preload("res://mods-unpacked/flantor-StoryMode/data/lava.gd")
const T := 24.0

var h
var k
var maze
var shaft: Vector2i
var cells: Array = []          # the way, tile cells, lair to the exit row under the shaft
var points: Array = []         # waypoints, global
var stage: String = "lair"
var best_y: float = INF
var log: Array = []
var detour_at: int = -1         # flyers: at this waypoint, a wrong turn first (a dead end's arm)
var detour_s: float = 1.4
var detoured: Dictionary = {}
var grid = null                 # the generator's tile grid of the maze
var leaps: int = 0              # walkers: jumps over a gap in the floor (#436)


func setup(p_h, p_k, p_maze, p_shaft: Vector2i) -> void:
	h = p_h
	k = p_k
	maze = p_maze
	shaft = p_shaft
	var td = Level.map.tileData
	var ocean: Dictionary = td.get_meta("story_ocean")
	var ch: Rect2i = td.get_meta("story_boss_chamber")
	var f = _MazeGen.funnel_of(ocean, ch)
	var g = _MazeGen.grid_of(f, maze.layout["tentacles"])
	grid = g
	# The entry nearest the keeper, through the crust, up into the pool.
	var kc: Vector2i = Vector2i(Level.map.getTileCoord(k.global_position))
	var entry: int = f.entries[0]
	for e: int in f.entries:
		if absi(e - kc.x) < absi(entry - kc.x):
			entry = e
	var goal := Vector2i(shaft.x, f.ceiling + 1)
	var d: PackedInt32Array = _MazeGen.bfs(g, g.cons, [goal])
	var cur := Vector2i(entry, f.bottom)
	if d[g.idx(cur.x, cur.y)] < 0:
		for e: int in f.entries:
			if d[g.idx(e, f.bottom)] >= 0:
				cur = Vector2i(e, f.bottom)
				entry = e
				break
	# Already in the maze (a load mid-climb): from where it is.
	var near_kc: Vector2i = Vector2i(-99999, 0)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var c: Vector2i = kc + Vector2i(dx, dy)
			if g.inside(c.x, c.y) and d[g.idx(c.x, c.y)] >= 0 and kc.y < f.bottom - 1:
				near_kc = c
	if near_kc.x != -99999:
		cur = near_kc
	cells = []
	if kc.y > f.floor_top:
		cells.append(Vector2i(entry, kc.y))
		cells.append(Vector2i(entry, f.floor_top))
	cells.append(cur)
	var guard: int = 0
	while d[g.idx(cur.x, cur.y)] > 0 and guard < 4000:
		guard += 1
		var d0: int = d[g.idx(cur.x, cur.y)]
		for o: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
			var n: Vector2i = cur + o
			if g.inside(n.x, n.y) and d[g.idx(n.x, n.y)] == d0 - 1:
				cur = n
				break
		cells.append(cur)
	cells.append(shaft)
	# Corners only (and every 4th cell on long runs, to keep on line).
	points = []
	for i in cells.size():
		var keep: bool = i == 0 or i == cells.size() - 1 or i % 4 == 0
		if not keep and i > 0 and i < cells.size() - 1:
			keep = (cells[i] - cells[i - 1]) != (cells[i + 1] - cells[i])
		if keep:
			points.append(Level.map.getTilePos(Vector2(cells[i])))


# The way drawn over the map (dev: `--botdraw`).
func draw_route() -> void:
	var n := _Route.new()
	n.points = points
	n.z_index = 60
	n.z_as_relative = false
	Level.map.add_child(n)


class _Route extends Node2D:
	var points: Array = []

	func _draw() -> void:
		for i in range(1, points.size()):
			draw_line(to_local(points[i - 1]), to_local(points[i]), Color(0.3, 1.0, 0.5, 0.8), 2.0)
		for i in points.size():
			draw_circle(to_local(points[i]), 3.0, Color(1, 1, 0.3))


func _rows(y: float) -> float:
	return (y - Level.map.getTilePos(Vector2.ZERO).y) / T


func _release_all() -> void:
	for a in ["ui_up", "ui_down", "ui_left", "ui_right"]:
		h.up(a)


# Follows `pts` by real input. `tick` is called every physics frame with the
# stage and the share of the way done.
func follow(pts: Array, tick: Callable, timeout: float, reach: float = 9.0) -> Dictionary:
	var i: int = 0
	var t0: float = h.now()
	var stuck_t: float = 0.0
	var best_d: float = INF
	var held: Dictionary = {}
	var jiggle: int = 0
	var ocean: Dictionary = Level.map.tileData.get_meta("story_ocean")
	var mid_row: float = (float(ocean["ceiling"]) + float(ocean["bottom"])) * 0.5
	while i < pts.size() and h.now() - t0 < timeout:
		await h.get_tree().physics_frame
		var p: Vector2 = k.global_position
		var row: float = _rows(p.y)
		stage = "lair" if row > float(ocean["bottom"]) + 1 else ("pool" if row > float(ocean["bottom"]) - 4 else ("mid" if row > mid_row else ("top" if row > float(ocean["ceiling"]) else "out")))
		best_y = minf(best_y, p.y)
		tick.call(stage, float(i) / float(pts.size()))
		var tgt: Vector2 = pts[i]
		var dv: Vector2 = tgt - p
		if dv.length() < reach or (i < pts.size() - 1 and _past(p, i, pts)):
			if i == detour_at and not detoured.has(i) and i + 1 < pts.size():
				# The wrong way along the corridor, then back.
				detoured[i] = {"from": Vector2i(Level.map.getTileCoord(p))}
				_release_all()
				held.clear()
				var away: String = "ui_left" if pts[i + 1].x > p.x else "ui_right"
				h.down(away)
				var t1: float = h.now()
				while h.now() - t1 < detour_s:
					await h.get_tree().physics_frame
					tick.call("detour", float(i) / float(pts.size()))
				h.up(away)
				detoured[i]["to"] = Vector2i(Level.map.getTileCoord(k.global_position))
				best_d = INF
				continue
			i += 1
			best_d = INF
			stuck_t = 0.0
			continue
		if dv.length() < best_d - 2.0:
			best_d = dv.length()
			stuck_t = 0.0
		else:
			stuck_t += 1.0 / 60.0
		var want: Dictionary = {}
		if dv.y < -4.0:
			want["ui_up"] = true
		elif dv.y > 4.0:
			want["ui_down"] = true
		if dv.x < -5.0:
			want["ui_left"] = true
		elif dv.x > 5.0:
			want["ui_right"] = true
		if stuck_t > 1.5:
			# Unstick: drop and side-step for a moment.
			jiggle += 1
			stuck_t = 0.0
			best_d = INF
			_release_all()
			held.clear()
			var side: String = "ui_left" if jiggle % 2 == 0 else "ui_right"
			h.down(side)
			for f in 12:
				await h.get_tree().physics_frame
			h.up(side)
			log.append({"jiggle at": Vector2i(Level.map.getTileCoord(p)), "waypoint": i})
			if jiggle > 40:
				break
			continue
		for a in ["ui_up", "ui_down", "ui_left", "ui_right"]:
			var w: bool = want.has(a)
			if w and not held.has(a):
				h.down(a)
				held[a] = true
			elif not w and held.has(a):
				h.up(a)
				held.erase(a)
	_release_all()
	return {"reached": i >= pts.size(), "waypoint": i, "of": pts.size(), "seconds": snappedf(h.now() - t0, 0.1), "stage": stage, "jiggles": jiggle,
		"at": Vector2i(Level.map.getTileCoord(k.global_position)), "log": log.slice(0, 12)}


# Already beyond waypoint i toward i+1 (overshot it along the way).
func _past(p: Vector2, i: int, pts: Array) -> bool:
	var a: Vector2 = pts[i]
	var b: Vector2 = pts[i + 1]
	var ab: Vector2 = b - a
	if ab.length() < 1.0:
		return true
	return (p - a).dot(ab) > 0.0 and (p - a).length() < 30.0 and absf((p - a).cross(ab.normalized())) < 10.0


func run_route(tick: Callable, timeout: float) -> Dictionary:
	if k.techId == "keeper3":
		return await _infiltrator(tick, timeout)
	return await follow(points, tick, timeout)


# Up shaft A to its top by real input; then (the winding mine route is #161's
# and #369's to test) put at the top of shaft C, just under the dome, and
# into the dome by real input.
func fly_home(tick: Callable, timeout: float) -> bool:
	var w: Array = [Level.map.getTilePos(Vector2(3.5, 100.0))]
	var res: Dictionary = await follow(w, func(_s, _f): tick.call(), timeout, 14.0)
	log.append({"shaft A": res})
	await h.teleport_tile(Vector2i(0, 3), k)
	await h.wait(0.3)
	h.down("ui_up")
	var home: bool = await h.until(func():
		tick.call()
		return k.isInsideDome, 12.0)
	h.up("ui_up")
	return home


# --- the Infiltrator ---------------------------------------------------------------
# It has no jetpack: it climbs by wall jumps (on a stalk beside the way, or
# rock) and its hook (thrown at a body or rock over the way, reeled in by
# holding up). The jump is the real keeper3_jump key (it reaches the
# Infiltrator since the #363 sweep's harness fix). The route as legs: each
# climb up to its top row, each level run walked.

func _infiltrator(tick: Callable, timeout: float) -> Dictionary:
	# The way as climbs and walks: each run of route cells going up is a climb
	# (to the top cell's row), each level run a walk.
	# Since #436 the way also drops back down a level: each run of route cells
	# going down is a drop (walk over the gap and fall).
	var legs: Array = []
	var i0: int = 0
	while i0 < cells.size() - 1:
		var dy: int = signi(cells[i0 + 1].y - cells[i0].y)
		var j: int = i0 + 1
		while j < cells.size() - 1 and signi(cells[j + 1].y - cells[j].y) == dy:
			j += 1
		legs.append({"up": dy < 0, "down": dy > 0, "from": cells[i0], "to": cells[j]})
		i0 = j
	var t0: float = h.now()
	var done: int = 0
	var jumps: int = 0
	var hooks: int = 0
	var drops: int = 0
	var notes: Array = []
	for leg: Dictionary in legs:
		if h.now() - t0 > timeout:
			break
		tick.call(stage, float(done) / float(legs.size()))
		var to_w: Vector2 = Level.map.getTilePos(Vector2(leg["to"]))
		if leg["up"]:
			var ok: bool = false
			for attempt in 3:
				var r: Dictionary = await _climb_to(to_w, tick, t0, timeout)
				jumps += int(r["jumps"])
				hooks += int(r["hooks"])
				if r["ok"]:
					ok = true
					break
			if not ok:
				notes.append({"stuck climbing to": leg["to"], "at": Vector2i(Level.map.getTileCoord(k.global_position))})
				break
		elif leg["down"]:
			if not await _drop_to(to_w, tick):
				notes.append({"stuck dropping to": leg["to"], "at": Vector2i(Level.map.getTileCoord(k.global_position))})
				break
			drops += 1
		else:
			if not await _walk_to(to_w.x, tick):
				notes.append({"stuck walking to": leg["to"], "at": Vector2i(Level.map.getTileCoord(k.global_position))})
				break
		done += 1
		_update_stage()
		best_y = minf(best_y, k.global_position.y)
	if is_instance_valid(k.hook):
		k.releaseHookInput()
	_release_all()
	var reached: bool = done >= legs.size()
	return {"reached": reached, "legs": done, "of": legs.size(), "seconds": snappedf(h.now() - t0, 0.1), "stage": stage, "wall jumps": jumps, "hooks": hooks, "drops": drops, "leaps": leaps,
		"at": Vector2i(Level.map.getTileCoord(k.global_position)), "rose rows": snappedf((points[0].y - best_y) / T, 0.1), "notes": notes}


# Down through a gap to `to` (#436): toward its column, then fall (the hook
# let go first).
func _drop_to(to: Vector2, tick: Callable) -> bool:
	if is_instance_valid(k.hook):
		k.releaseHookInput()
	var side: String = ""
	for f in 180:
		await h.get_tree().physics_frame
		tick.call(stage, 0.0)
		if k.global_position.y >= to.y - 14.0:
			break
		var dx: float = to.x - k.global_position.x
		var want: String = "" if absf(dx) < 5.0 else ("ui_right" if dx > 0.0 else "ui_left")
		if want != side:
			if side != "":
				h.up(side)
			if want != "":
				h.down(want)
			side = want
	if side != "":
		h.up(side)
	return k.global_position.y >= to.y - 14.0


# No floor (rib or rock, on the generator's line grid) under the cell just
# ahead of the keeper, short of the walk's end.
func _floor_gap_ahead(dir: int, to_x: float) -> bool:
	if grid == null:
		return false
	var c: Vector2i = Vector2i(Level.map.getTileCoord(k.global_position + Vector2(float(dir) * 20.0, 0.0)))
	if (to_x - Level.map.getTilePos(Vector2(c)).x) * float(dir) < 12.0:
		return false
	for dy in [1, 2]:
		var b: Vector2i = c + Vector2i(0, dy)
		if not grid.inside(b.x, b.y) or grid.line[grid.idx(b.x, b.y)] != _MazeGen.FREE:
			return false
	return true


# Walks (with a hop when blocked) to x.
func _walk_to(x: float, tick: Callable) -> bool:
	var side: String = "ui_left" if x < k.global_position.x else "ui_right"
	h.down(side)
	var last_x: float = k.global_position.x
	var still: int = 0
	var ok: bool = false
	for f in 600:
		await h.get_tree().physics_frame
		tick.call(stage, 0.0)
		if (x - k.global_position.x) * (1.0 if side == "ui_right" else -1.0) < 4.0:
			ok = true
			break
		# A gap in the floor ahead (#436: a branch's way down into a dead end
		# under the route): leap it.
		if k.is_on_floor() and _floor_gap_ahead(1 if side == "ui_right" else -1, x):
			leaps += 1
			h.down("keeper3_jump")
			await _frames(14)
			h.up("keeper3_jump")
		if absf(k.global_position.x - last_x) < 0.3:
			still += 1
			if still % 20 == 19:
				h.down("keeper3_jump")
				await _frames(10)
				h.up("keeper3_jump")
		else:
			still = 0
		last_x = k.global_position.x
		if still > 150:
			break
	h.up(side)
	return ok


# Up to `to` (its row): wall jumps on the nearest wall (a stalk beside the way,
# or rock), else the hook at something over it.
func _climb_to(to: Vector2, tick: Callable, t0: float, timeout: float) -> Dictionary:
	var jumps: int = 0
	var hooks: int = 0
	for n in 24:
		if k.global_position.y < to.y + 18.0:
			# Up: onto the floor beside it (the rib top), toward the way on.
			return {"ok": true, "jumps": jumps, "hooks": hooks}
		if h.now() - t0 > timeout:
			break
		tick.call(stage, 0.0)
		var wall: int = _wall_side(to)
		if wall != 0:
			var toward: String = "ui_right" if wall > 0 else "ui_left"
			var away: String = "ui_left" if wall > 0 else "ui_right"
			h.down(toward)
			# Off the floor first: a wall slide starts in the air.
			if k.is_on_floor():
				h.down("keeper3_jump")
				await _frames(8)
				h.up("keeper3_jump")
			var sliding: bool = false
			for f in 30:
				await _frames(1)
				if k.wallSlideActive:
					sliding = true
					break
			if sliding:
				h.down("keeper3_jump")
				h.up(toward)
				h.down(away)
				await _frames(6)
				h.up(away)
				h.down(toward)
				await _frames(10)
				h.up("keeper3_jump")
				h.up(toward)
				jumps += 1
				continue
			h.up(toward)
		# The hook, at something solid over the target.
		if is_instance_valid(k.hook):
			k.releaseHookInput()
			await _frames(2)
		var aim: Vector2 = _hook_target(k.global_position, to)
		if k.is_on_floor():
			h.down("keeper3_jump")
			await _frames(8)
			h.up("keeper3_jump")
		k.networkThrowHook((aim - k.global_position).normalized(), k.global_position)
		hooks += 1
		await h.until(func(): return k.hook != null and is_instance_valid(k.hook) and k.hook.has_hit, 0.8)
		h.down("ui_up")
		await _frames(45)
		h.up("ui_up")
		if k.chainHanging:
			var side: String = "ui_left" if to.x < k.global_position.x else "ui_right"
			h.down(side)
			await _frames(4)
			h.down("keeper3_jump")
			await _frames(10)
			h.up("keeper3_jump")
			await _frames(16)
			h.up(side)
	return {"ok": k.global_position.y < to.y + 18.0, "jumps": jumps, "hooks": hooks}


# Which side a wall to climb is on, near the keeper and reaching up toward
# `to`: a maze stalk's body, a great tentacle's, or rock (1 right, -1 left, 0 none).
func _wall_side(to: Vector2) -> int:
	var p: Vector2 = k.global_position
	var best: float = 3.2 * T
	var side: int = 0
	var bodies: Array = []
	for r in maze.rigs:
		if absf(r.base_angle + PI / 2.0) < 0.2:
			bodies.append_array(r.bodies())
	var ot = Level.map.get_node_or_null("StoryOceanTentacles")
	if ot != null:
		for r in ot.rigs:
			bodies.append_array(r.bodies())
	for b in bodies:
		if not b.visible:
			continue
		var bp: Vector2 = b.global_position
		if bp.y > p.y + 12.0 or bp.y < p.y - 50.0:
			continue
		var dx: float = bp.x - p.x
		if absf(dx) < best:
			best = absf(dx)
			side = 1 if dx > 0.0 else -1
	if side != 0:
		return side
	var c: Vector2i = Vector2i(Level.map.getTileCoord(p))
	for d in [1, 2]:
		if not Level.map.is_tile_empty(c + Vector2i(d, 0)):
			return 1
		if not Level.map.is_tile_empty(c + Vector2i(-d, 0)):
			return -1
	return 0


func _update_stage() -> void:
	var ocean: Dictionary = Level.map.tileData.get_meta("story_ocean")
	var row: float = _rows(k.global_position.y)
	var mid_row: float = (float(ocean["ceiling"]) + float(ocean["bottom"])) * 0.5
	stage = "lair" if row > float(ocean["bottom"]) + 1 else ("pool" if row > float(ocean["bottom"]) - 4 else ("mid" if row > mid_row else ("top" if row > float(ocean["ceiling"]) else "out")))


func _frames(n: int) -> void:
	for f in n:
		await h.get_tree().physics_frame


# Something solid to hook: a maze body or rock cell up toward `tgt` (a ray
# from the keeper toward a point a little over the waypoint).
func _hook_target(p: Vector2, tgt: Vector2) -> Vector2:
	var space = k.get_world_2d().direct_space_state
	var best: Vector2 = tgt + Vector2(0, -40)
	for off in [Vector2(0, -40), Vector2(-24, -48), Vector2(24, -48), Vector2(0, -90), Vector2(-40, -20), Vector2(40, -20)]:
		var q := PhysicsRayQueryParameters2D.create(p, tgt + off, 1)
		q.exclude = [k.get_rid()]
		var r: Dictionary = space.intersect_ray(q)
		if not r.is_empty() and p.distance_to(r["position"]) > 30.0:
			return r["position"]
	return best
