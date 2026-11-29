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


# Up shaft A, dug straight on to the dome.
func fly_home(tick: Callable, timeout: float) -> bool:
	var pts: Array = [Vector2(3.5, -1.0)]
	var w: Array = pts.map(func(c): return Level.map.getTilePos(Vector2.ZERO) + c * T)
	var res: Dictionary = await follow(w, func(_s, _f): tick.call(), timeout, 14.0)
	h.down("ui_up")
	var home: bool = await h.until(func():
		tick.call()
		return k.isInsideDome, 12.0)
	h.up("ui_up")
	return home


# --- the Infiltrator ---------------------------------------------------------------
# It has no jetpack: it climbs by throwing its hook at a body or rock above and
# reeling in (holding up), and by wall jumps. The harness's keeper3_jump key
# doesn't reach it in a background window, so the jump is handed on the way
# Keeper3InputProcessor does (t364_climb). Each waypoint above: hook something
# solid up near it; level ones: walk.

func _infiltrator(tick: Callable, timeout: float) -> Dictionary:
	var i: int = 0
	var t0: float = h.now()
	var throws: int = 0
	var hits: int = 0
	var fails: int = 0
	while i < points.size() and h.now() - t0 < timeout:
		var p: Vector2 = k.global_position
		tick.call(stage, float(i) / float(points.size()))
		var tgt: Vector2 = points[i]
		var dv: Vector2 = tgt - p
		if dv.length() < 16.0 or (i < points.size() - 1 and _past(p, i, points)):
			i += 1
			fails = 0
			continue
		if dv.y < -20.0:
			# Up: hook a body or rock above, toward the waypoint, and reel in.
			var aim: Vector2 = _hook_target(p, tgt)
			if is_instance_valid(k.hook):
				k.releaseHookInput()
				await _frames(2)
			# A jump first (the hook goes further from the air).
			if k.is_on_floor():
				k.justPressedUp = true
				k.pressingUp = true
				await _frames(8)
				k.pressingUp = false
			k.networkThrowHook((aim - k.global_position).normalized(), k.global_position)
			throws += 1
			var hit: bool = await h.until(func(): return k.hook != null and is_instance_valid(k.hook) and k.hook.has_hit, 0.8)
			if hit:
				hits += 1
			h.down("ui_up")
			var y0: float = k.global_position.y
			for f in 50:
				await _frames(1)
				tick.call(stage, float(i) / float(points.size()))
			h.up("ui_up")
			# Hanging under it: swing toward the waypoint and jump off.
			if k.chainHanging:
				var side: String = "ui_left" if tgt.x < k.global_position.x else "ui_right"
				h.down(side)
				await _frames(4)
				k.justPressedUp = true
				k.pressingUp = true
				await _frames(10)
				k.pressingUp = false
				await _frames(14)
				h.up(side)
			if k.global_position.y > y0 - 6.0:
				fails += 1
			else:
				fails = 0
		else:
			# Level or down: walk (or drop) toward it.
			var side: String = "ui_left" if dv.x < 0.0 else "ui_right"
			h.down(side)
			var moved: float = k.global_position.x
			for f in 20:
				await _frames(1)
				if absf(points[i].x - k.global_position.x) < 6.0:
					break
			h.up(side)
			if absf(k.global_position.x - moved) < 2.0:
				fails += 1
				# Blocked: a small jump over it.
				k.justPressedUp = true
				k.pressingUp = true
				h.down(side)
				await _frames(12)
				k.pressingUp = false
				h.up(side)
		_update_stage()
		best_y = minf(best_y, k.global_position.y)
		if fails > 14:
			break
	if is_instance_valid(k.hook):
		k.releaseHookInput()
	_release_all()
	return {"reached": i >= points.size(), "waypoint": i, "of": points.size(), "seconds": snappedf(h.now() - t0, 0.1), "stage": stage, "throws": throws, "hook hits": hits,
		"at": Vector2i(Level.map.getTileCoord(k.global_position)), "rose rows": snappedf((points[0].y - best_y) / T, 0.1)}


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
